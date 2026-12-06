using System.Globalization;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class PayHereService : IPayHereService
    {
        private readonly AppDbContext _context;
        private readonly IUserRepository _userRepository;
        private readonly IOrderRepository _orderRepository;
        private readonly PayHereConfig _config;
        private readonly string _bridgeSigningSecret;

        public PayHereService(
            AppDbContext context,
            IUserRepository userRepository,
            IOrderRepository orderRepository,
            IOptions<PayHereConfig> config,
            IConfiguration? configuration = null)
        {
            _context = context;
            _userRepository = userRepository;
            _orderRepository = orderRepository;
            _config = config.Value;
            _bridgeSigningSecret = configuration?["Jwt:Key"]
                ?? "Surplify-PayHere-Bridge-Signing-Key-2026";
        }

        public async Task<PayHereInitiateResponseDto> InitiateCheckoutAsync(
            Guid orderId,
            string firebaseUid,
            string publicApiBaseUrl)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.BuyerUserId != buyer.Id)
                throw new UnauthorizedAccessException("You can only initiate payment for your own order.");

            if (order.PaymentMethod != PaymentMethod.OnlinePayHere)
                throw new InvalidOperationException("Only online PayHere orders support online checkout initiation.");

            if (order.Status == OrderStatus.Cancelled || order.Status == OrderStatus.Rejected)
                throw new InvalidOperationException("Cannot pay for a cancelled or rejected order.");

            if (order.PaymentStatus == PaymentStatus.Paid)
                throw new InvalidOperationException("This order has already been paid.");

            var amountFormatted = order.TotalAmount.ToString("0.00", CultureInfo.InvariantCulture);
            var orderIdStr = order.Id.ToString("D");
            var hash = ComputeCheckoutHash(orderIdStr, order.TotalAmount, "LKR");

            var (firstName, lastName) = SplitName(buyer.Name);
            var itemsSummary = order.Items.Count == 0
                ? "Surplify Produce Order"
                : string.Join(", ", order.Items.Take(3).Select(i => $"{i.Produce?.Title ?? "Produce"} x{i.Quantity}"))
                  + (order.Items.Count > 3 ? $" +{order.Items.Count - 3} more" : string.Empty);

            var cleanBase = publicApiBaseUrl.TrimEnd('/');
            var notifyUrl = !string.IsNullOrWhiteSpace(_config.NotifyUrl)
                ? _config.NotifyUrl
                : $"{cleanBase}/api/payments/payhere/notify";
            var returnUrl = !string.IsNullOrWhiteSpace(_config.ReturnUrl)
                ? _config.ReturnUrl
                : $"{cleanBase}/api/payments/payhere/return";
            var cancelUrl = !string.IsNullOrWhiteSpace(_config.CancelUrl)
                ? _config.CancelUrl
                : $"{cleanBase}/api/payments/payhere/cancel";

            var bridgeToken = ComputeBridgeToken(order.Id);
            var bridgeUrl = $"{cleanBase}/api/payments/payhere/checkout/{order.Id:D}?token={Uri.EscapeDataString(bridgeToken)}";

            var configuredMobileSecret = ResolveConfiguredSecret(_config.MobileMerchantSecret);

            return new PayHereInitiateResponseDto
            {
                OrderId = order.Id,
                ShortOrderCode = FormatShortCode(order.Id),
                Sandbox = _config.Sandbox,
                AllowSandboxMock = _config.Sandbox && _config.AllowSandboxMock,
                CheckoutActionUrl = _config.CheckoutActionUrl,
                HostedCheckoutBridgeUrl = bridgeUrl,
                MerchantId = _config.MerchantId,
                MobileMerchantSecret = configuredMobileSecret,
                ReturnUrl = returnUrl,
                CancelUrl = cancelUrl,
                NotifyUrl = notifyUrl,
                Currency = "LKR",
                Amount = order.TotalAmount,
                AmountFormatted = amountFormatted,
                Hash = hash,
                ItemsSummary = itemsSummary,
                Items = itemsSummary,
                FirstName = firstName,
                LastName = lastName,
                Email = string.IsNullOrWhiteSpace(buyer.Email) ? "buyer@surplify.lk" : buyer.Email.Trim(),
                Phone = !string.IsNullOrWhiteSpace(order.ContactPhone)
                    ? order.ContactPhone.Trim()
                    : (buyer.Phone ?? "+94770000000"),
                Address = !string.IsNullOrWhiteSpace(order.DeliveryStreet)
                    ? order.DeliveryStreet.Trim()
                    : (buyer.AddressLine1 ?? "Colombo"),
                City = !string.IsNullOrWhiteSpace(order.DeliveryCity)
                    ? order.DeliveryCity.Trim()
                    : (buyer.City ?? "Colombo"),
                Country = "Sri Lanka"
            };
        }

        public async Task<string> BuildHostedCheckoutHtmlAsync(Guid orderId, string checkoutToken)
        {
            var expectedToken = ComputeBridgeToken(orderId);
            if (!FixedTimeEquals(checkoutToken?.Trim() ?? string.Empty, expectedToken))
                throw new UnauthorizedAccessException("Invalid or expired checkout link.");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.PaymentMethod != PaymentMethod.OnlinePayHere)
                throw new InvalidOperationException("Order is not an online PayHere order.");

            if (order.PaymentStatus == PaymentStatus.Paid)
            {
                return BuildStatusHtml("Payment Confirmed", "This order has already been paid. You can return to the Surplify app.");
            }

            var buyer = order.BuyerUser;
            var (firstName, lastName) = SplitName(buyer?.Name ?? "Surplify Buyer");
            var amountFormatted = order.TotalAmount.ToString("0.00", CultureInfo.InvariantCulture);
            var orderIdStr = order.Id.ToString("D");
            var hash = ComputeCheckoutHash(orderIdStr, order.TotalAmount, "LKR");
            var itemsSummary = order.Items.Count == 0
                ? "Surplify Produce Order"
                : string.Join(", ", order.Items.Take(3).Select(i => $"{i.Produce?.Title ?? "Produce"} x{i.Quantity}"));

            string Enc(string? v) => WebUtility.HtmlEncode(v ?? string.Empty);

            return $@"<!DOCTYPE html>
<html lang=""en"">
<head>
  <meta charset=""utf-8"" />
  <meta name=""viewport"" content=""width=device-width, initial-scale=1"" />
  <title>Redirecting to PayHere — Surplify</title>
  <style>
    body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: #f6faf7; color: #0f172a; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; padding: 24px; }}
    .card {{ background: #ffffff; border: 1px solid #dce7df; border-radius: 18px; padding: 28px; max-width: 420px; width: 100%; text-align: center; box-shadow: 0 8px 24px rgba(15, 23, 42, 0.06); }}
    .btn {{ background: #1f7a4d; color: #ffffff; border: 0; border-radius: 12px; padding: 12px 20px; font-weight: 600; cursor: pointer; width: 100%; margin-top: 16px; }}
  </style>
</head>
<body onload=""document.getElementById('payhere-form').submit();"">
  <div class=""card"">
    <h2>Redirecting to PayHere</h2>
    <p>Order {Enc(FormatShortCode(order.Id))} &middot; LKR {Enc(amountFormatted)}</p>
    <form id=""payhere-form"" method=""post"" action=""{Enc(_config.CheckoutActionUrl)}"">
      <input type=""hidden"" name=""merchant_id"" value=""{Enc(_config.MerchantId)}"" />
      <input type=""hidden"" name=""return_url"" value=""{Enc(_config.ReturnUrl)}"" />
      <input type=""hidden"" name=""cancel_url"" value=""{Enc(_config.CancelUrl)}"" />
      <input type=""hidden"" name=""notify_url"" value=""{Enc(_config.NotifyUrl)}"" />
      <input type=""hidden"" name=""order_id"" value=""{Enc(orderIdStr)}"" />
      <input type=""hidden"" name=""items"" value=""{Enc(itemsSummary)}"" />
      <input type=""hidden"" name=""currency"" value=""LKR"" />
      <input type=""hidden"" name=""amount"" value=""{Enc(amountFormatted)}"" />
      <input type=""hidden"" name=""first_name"" value=""{Enc(firstName)}"" />
      <input type=""hidden"" name=""last_name"" value=""{Enc(lastName)}"" />
      <input type=""hidden"" name=""email"" value=""{Enc(string.IsNullOrWhiteSpace(buyer?.Email) ? "buyer@surplify.lk" : buyer!.Email)}"" />
      <input type=""hidden"" name=""phone"" value=""{Enc(!string.IsNullOrWhiteSpace(order.ContactPhone) ? order.ContactPhone : (buyer?.Phone ?? "+94770000000"))}"" />
      <input type=""hidden"" name=""address"" value=""{Enc(!string.IsNullOrWhiteSpace(order.DeliveryStreet) ? order.DeliveryStreet : (buyer?.AddressLine1 ?? "Colombo"))}"" />
      <input type=""hidden"" name=""city"" value=""{Enc(!string.IsNullOrWhiteSpace(order.DeliveryCity) ? order.DeliveryCity : (buyer?.City ?? "Colombo"))}"" />
      <input type=""hidden"" name=""country"" value=""Sri Lanka"" />
      <input type=""hidden"" name=""hash"" value=""{Enc(hash)}"" />
      <button type=""submit"" class=""btn"">Continue to PayHere</button>
    </form>
  </div>
</body>
</html>";
        }

        public async Task<bool> HandleNotifyWebhookAsync(PayHereNotifyFormDto form)
        {
            if (form == null || !VerifyNotifySignature(form))
                return false;

            if (!Guid.TryParse(form.order_id, out var orderId))
                return false;

            var order = await _context.Orders.FirstOrDefaultAsync(o => o.Id == orderId);
            if (order == null || order.PaymentMethod != PaymentMethod.OnlinePayHere)
                return false;

            // Validate amount matches order total
            if (!decimal.TryParse(form.payhere_amount, NumberStyles.Number, CultureInfo.InvariantCulture, out var paidAmount)
                || Math.Abs(paidAmount - order.TotalAmount) > 0.01m)
            {
                return false;
            }

            var now = DateTime.UtcNow;
            var statusCode = form.status_code?.Trim();

            // PayHere status_code: 2 = Success, 0 = Pending, -1 = Canceled, -2 = Failed, -3 = Chargedback
            if (statusCode == "2")
            {
                // Idempotent: already paid -> treat as valid 200 OK
                if (order.PaymentStatus == PaymentStatus.Paid)
                    return true;

                order.PaymentStatus = PaymentStatus.Paid;
                order.PayHerePaymentId = string.IsNullOrWhiteSpace(form.payment_id)
                    ? order.PayHerePaymentId
                    : form.payment_id.Trim();
                order.PaidAt ??= now;
                order.UpdatedAt = now;
                await _context.SaveChangesAsync();
                return true;
            }

            if (statusCode is "-1" or "-2")
            {
                if (order.PaymentStatus == PaymentStatus.Pending)
                {
                    order.PaymentStatus = PaymentStatus.Failed;
                    order.UpdatedAt = now;
                    await _context.SaveChangesAsync();
                }
                return true;
            }

            if (statusCode == "-3")
            {
                order.RequiresAdminReview = true;
                order.AdminReviewReason = "PayHere chargeback notification received.";
                order.UpdatedAt = now;
                await _context.SaveChangesAsync();
                return true;
            }

            return true;
        }

        public async Task<OrderPaymentStatusDto> GetOrderPaymentStatusAsync(Guid orderId, string firebaseUid, bool isAdmin = false)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            var isBuyer = order.BuyerUserId == user.Id;
            var isSeller = order.SellerStore != null && order.SellerStore.UserId == user.Id;
            var isDriver = order.AssignedDriver != null && order.AssignedDriver.UserId == user.Id;

            if (!isBuyer && !isSeller && !isDriver && !isAdmin)
                throw new UnauthorizedAccessException("You are not authorized to view payment status for this order.");

            return MapPaymentStatus(order);
        }

        public async Task<OrderPaymentStatusDto> CompleteSandboxMockPaymentAsync(Guid orderId, string firebaseUid)
        {
            if (!_config.Sandbox || !_config.AllowSandboxMock)
                throw new InvalidOperationException("Sandbox mock payment completion is disabled in this environment.");

            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var order = await _context.Orders.FirstOrDefaultAsync(o => o.Id == orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.BuyerUserId != buyer.Id)
                throw new UnauthorizedAccessException("You can only complete payment for your own order.");

            if (order.PaymentMethod != PaymentMethod.OnlinePayHere)
                throw new InvalidOperationException("Only Online PayHere orders can be completed via sandbox mock.");

            if (order.Status == OrderStatus.Cancelled || order.Status == OrderStatus.Rejected)
                throw new InvalidOperationException("Cannot complete payment for a cancelled or rejected order.");

            if (order.PaymentStatus != PaymentStatus.Paid)
            {
                var now = DateTime.UtcNow;
                order.PaymentStatus = PaymentStatus.Paid;
                order.PayHerePaymentId = $"PH-SBX-{now:yyyyMMddHHmmss}-{order.Id.ToString("N")[..6].ToUpperInvariant()}";
                order.PaidAt = now;
                order.UpdatedAt = now;
                await _context.SaveChangesAsync();
            }

            return MapPaymentStatus(order);
        }

        public string ComputeCheckoutHash(string orderId, decimal amount, string currency = "LKR")
        {
            var amountFormatted = amount.ToString("0.00", CultureInfo.InvariantCulture);
            var secretHash = ComputeUpperMd5(_config.MerchantSecret);
            var raw = $"{_config.MerchantId}{orderId}{amountFormatted}{currency}{secretHash}";
            return ComputeUpperMd5(raw);
        }

        public bool VerifyNotifySignature(PayHereNotifyFormDto form)
        {
            if (string.IsNullOrWhiteSpace(form.merchant_id)
                || string.IsNullOrWhiteSpace(form.order_id)
                || string.IsNullOrWhiteSpace(form.payhere_amount)
                || string.IsNullOrWhiteSpace(form.payhere_currency)
                || string.IsNullOrWhiteSpace(form.status_code)
                || string.IsNullOrWhiteSpace(form.md5sig))
            {
                return false;
            }

            if (!string.Equals(form.merchant_id.Trim(), _config.MerchantId.Trim(), StringComparison.Ordinal))
                return false;

            var receivedSig = form.md5sig.Trim().ToUpperInvariant();
            var prefix = $"{form.merchant_id.Trim()}{form.order_id.Trim()}{form.payhere_amount.Trim()}{form.payhere_currency.Trim()}{form.status_code.Trim()}";

            // 1. Try MobileMerchantSecret first (PayHere Mobile SDK App secret)
            var mobileSecret = ResolveConfiguredSecret(_config.MobileMerchantSecret);
            if (!string.IsNullOrEmpty(mobileSecret))
            {
                var mobileExpected = ComputeUpperMd5($"{prefix}{ComputeUpperMd5(mobileSecret)}");
                if (FixedTimeEquals(receivedSig, mobileExpected))
                    return true;
            }

            // 2. Fall back to web MerchantSecret
            var webSecret = ResolveConfiguredSecret(_config.MerchantSecret);
            if (!string.IsNullOrEmpty(webSecret))
            {
                var webExpected = ComputeUpperMd5($"{prefix}{ComputeUpperMd5(webSecret)}");
                if (FixedTimeEquals(receivedSig, webExpected))
                    return true;
            }

            return false;
        }

        private static string? ResolveConfiguredSecret(string? raw)
        {
            if (string.IsNullOrWhiteSpace(raw))
                return null;
            var trimmed = raw.Trim();
            if (trimmed.StartsWith('<') && trimmed.EndsWith('>'))
                return null;
            return trimmed;
        }

        public static string BuildStatusHtml(string heading, string body)
        {
            var h = WebUtility.HtmlEncode(heading);
            var b = WebUtility.HtmlEncode(body);
            return $@"<!DOCTYPE html>
<html lang=""en"">
<head>
  <meta charset=""utf-8"" />
  <meta name=""viewport"" content=""width=device-width, initial-scale=1"" />
  <title>{h} — Surplify</title>
  <style>
    body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: #f6faf7; color: #0f172a; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; padding: 24px; }}
    .card {{ background: #ffffff; border: 1px solid #dce7df; border-radius: 18px; padding: 28px; max-width: 420px; width: 100%; text-align: center; box-shadow: 0 8px 24px rgba(15, 23, 42, 0.06); }}
    h2 {{ color: #1f7a4d; margin-top: 0; }}
  </style>
</head>
<body>
  <div class=""card"">
    <h2>{h}</h2>
    <p>{b}</p>
  </div>
</body>
</html>";
        }

        private string ComputeBridgeToken(Guid orderId)
        {
            var keyBytes = Encoding.UTF8.GetBytes(_bridgeSigningSecret);
            var msgBytes = Encoding.UTF8.GetBytes($"SURPLIFY_PH_BRIDGE_V1|{orderId:N}");
            var hash = HMACSHA256.HashData(keyBytes, msgBytes);
            return Convert.ToHexString(hash.AsSpan(0, 16)).ToLowerInvariant();
        }

        private static string ComputeUpperMd5(string input)
        {
            var hashBytes = MD5.HashData(Encoding.UTF8.GetBytes(input ?? string.Empty));
            return Convert.ToHexString(hashBytes).ToUpperInvariant();
        }

        private static bool FixedTimeEquals(string left, string right)
        {
            var leftBytes = Encoding.UTF8.GetBytes(left);
            var rightBytes = Encoding.UTF8.GetBytes(right);
            return CryptographicOperations.FixedTimeEquals(leftBytes, rightBytes);
        }

        private static (string FirstName, string LastName) SplitName(string? fullName)
        {
            var clean = (fullName ?? string.Empty).Trim();
            if (string.IsNullOrEmpty(clean))
                return ("Surplify", "Customer");

            var parts = clean.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length == 1)
                return (parts[0], "User");

            return (parts[0], string.Join(" ", parts.Skip(1)));
        }

        private static string FormatShortCode(Guid orderId)
        {
            var clean = orderId.ToString("N").ToUpperInvariant();
            return $"#A{(clean.Length >= 4 ? clean[^4..] : clean.PadLeft(4, '0'))}";
        }

        private static OrderPaymentStatusDto MapPaymentStatus(Domain.Entities.Order order)
        {
            return new OrderPaymentStatusDto
            {
                OrderId = order.Id,
                PaymentMethod = order.PaymentMethod,
                PaymentStatus = order.PaymentStatus,
                ProduceSubtotal = order.ProduceSubtotal > 0m ? order.ProduceSubtotal : Math.Max(0m, order.TotalAmount - order.DeliveryFee),
                DeliveryFee = order.DeliveryFee,
                TotalAmount = order.TotalAmount,
                PayHerePaymentId = order.PayHerePaymentId,
                PaidAt = order.PaidAt,
                IsSettled = order.IsSettled,
                SettledAt = order.SettledAt
            };
        }
    }
}
