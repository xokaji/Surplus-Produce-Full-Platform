using System.Text.RegularExpressions;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Services
{
    public class UserService : IUserService
    {
        private static readonly Regex EmailRegex = new(@"^[^\s@]+@[^\s@]+\.[^\s@]+$", RegexOptions.Compiled);
        private static readonly Regex SriLankaPhoneRegex = new(@"^(?:\+94|0)\d{9}$", RegexOptions.Compiled);
        private static readonly Regex PostalCodeRegex = new(@"^\d{5}$", RegexOptions.Compiled);

        private static readonly HashSet<string> SriLankaDistricts = new(StringComparer.OrdinalIgnoreCase)
        {
            "Ampara",
            "Anuradhapura",
            "Badulla",
            "Batticaloa",
            "Colombo",
            "Galle",
            "Gampaha",
            "Hambantota",
            "Jaffna",
            "Kalutara",
            "Kandy",
            "Kegalle",
            "Kilinochchi",
            "Kurunegala",
            "Mannar",
            "Matale",
            "Matara",
            "Monaragala",
            "Mullaitivu",
            "Nuwara Eliya",
            "Polonnaruwa",
            "Puttalam",
            "Ratnapura",
            "Trincomalee",
            "Vavuniya",
        };

        private readonly IUserRepository _userRepository;

        public UserService(IUserRepository userRepository)
        {
            _userRepository = userRepository;
        }

        public async Task<User> GetCurrentUserAsync(string firebaseUid)
        {
            return await _userRepository.GetByFirebaseUidAsync(firebaseUid);
        }

        public async Task<User> GetUserProfileAsync(string firebaseUid)
        {
            return await _userRepository.GetByFirebaseUidAsync(firebaseUid);
        }

        public async Task<User> UpdateUserProfileAsync(string firebaseUid, string name, string? email, string phone, string addressLine1, string city, string country, string postalCode, string? profileImageUrl)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            if (user == null)
                throw new Exception("User not found");

            var resolvedEmail = !string.IsNullOrWhiteSpace(email)
                ? email.Trim()
                : (user.Email?.Trim() ?? string.Empty);

            ValidateBuyerProfile(name, resolvedEmail, phone, addressLine1, city, country, postalCode);

            user.Name = name?.Trim() ?? string.Empty;
            user.Email = resolvedEmail;
            user.Phone = phone?.Trim() ?? string.Empty;
            user.AddressLine1 = addressLine1?.Trim() ?? string.Empty;
            user.City = city?.Trim() ?? string.Empty;
            user.Country = country?.Trim() ?? string.Empty;
            user.PostalCode = postalCode?.Trim() ?? string.Empty;
            user.ProfileImageUrl = string.IsNullOrWhiteSpace(profileImageUrl)
                ? null
                : profileImageUrl.Trim();
            user.ProfileCompleted =
                !string.IsNullOrWhiteSpace(user.AddressLine1) &&
                !string.IsNullOrWhiteSpace(user.City) &&
                !string.IsNullOrWhiteSpace(user.Country) &&
                !string.IsNullOrWhiteSpace(user.PostalCode);

            await _userRepository.UpdateAsync(user);
            return user;
        }

        public async Task<User> CompleteProfileAsync(string firebaseUid, string addressLine1, string city, string country, string postalCode)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            if (user == null)
                throw new Exception("User not found");

            ValidateLocationProfile(addressLine1, city, country, postalCode);

            user.AddressLine1 = addressLine1.Trim();
            user.City = city.Trim();
            user.Country = country.Trim();
            user.PostalCode = postalCode.Trim();
            user.ProfileCompleted = true;

            await _userRepository.UpdateAsync(user);

            return user;
        }

        public async Task<User> CreateUserAsync(User user)
        {
            await _userRepository.AddAsync(user);
            return user;
        }

        public async Task<List<User>> GetAllUsersAsync()
        {
            return await _userRepository.GetAllAsync();
        }

        public async Task SuspendUserAsync(Guid userId)
        {
            var user = await _userRepository.GetByIdAsync(userId);

            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = true;

            await _userRepository.UpdateAsync(user);
        }

        public async Task ActivateUserAsync(Guid userId)
        {
            var user = await _userRepository.GetByIdAsync(userId);

            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = false;

            await _userRepository.UpdateAsync(user);
        }

        public static bool IsValidSriLankaPhone(string phone)
            => !string.IsNullOrWhiteSpace(phone) && SriLankaPhoneRegex.IsMatch(phone.Trim());

        public static bool IsValidName(string name)
        {
            var value = name?.Trim() ?? string.Empty;
            return value.Length >= 2 && value.Length <= 60;
        }

        private static void ValidateBuyerProfile(
            string name,
            string email,
            string phone,
            string addressLine1,
            string city,
            string country,
            string postalCode)
        {
            if (!IsValidName(name))
                throw new ArgumentException("Name must be between 2 and 60 characters.");
            if (string.IsNullOrWhiteSpace(email) || !EmailRegex.IsMatch(email.Trim()))
                throw new ArgumentException("Email format is invalid.");
            if (!IsValidSriLankaPhone(phone))
                throw new ArgumentException("Phone must be in Sri Lanka format: 0XXXXXXXXX or +94XXXXXXXXX.");

            ValidateLocationProfile(addressLine1, city, country, postalCode);
        }

        private static void ValidateLocationProfile(
            string addressLine1,
            string city,
            string country,
            string postalCode)
        {
            if (string.IsNullOrWhiteSpace(addressLine1) || addressLine1.Trim().Length < 5)
                throw new ArgumentException("Address line is required and must be at least 5 characters.");

            if (string.IsNullOrWhiteSpace(country) || !country.Trim().Equals("Sri Lanka", StringComparison.OrdinalIgnoreCase))
                throw new ArgumentException("Country must be Sri Lanka.");

            if (string.IsNullOrWhiteSpace(city) || !SriLankaDistricts.Contains(city.Trim()))
                throw new ArgumentException("City must be a valid Sri Lankan district.");

            if (string.IsNullOrWhiteSpace(postalCode) || !PostalCodeRegex.IsMatch(postalCode.Trim()))
                throw new ArgumentException("Postal code must be 5 digits.");
        }
    }
}
