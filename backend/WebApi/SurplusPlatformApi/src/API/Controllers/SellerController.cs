using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/[controller]")]
    [ApiController]
    public class SellerController : ControllerBase
    {
        private readonly AppDbContext _context;

        public SellerController(AppDbContext context)
        {
            _context = context;
        }

        [HttpPost("create-store")]
        public async Task<IActionResult> CreateStore([FromBody] CreateSellerDto dto)
        {
            var userId = Guid.Parse(User.FindFirst("UserId").Value);

            var store = new SellerStore
            {
                UserId = userId,
                StoreName = dto.StoreName,
                StoreDescription = dto.StoreDescription,
                BusinessPhone = dto.BusinessPhone,
                BusinessAddress = dto.BusinessAddress,
                City = dto.City,
                Country = dto.Country
            };

            _context.SellerStores.Add(store);
            await _context.SaveChangesAsync();

            return Ok(new
            {
                id = store.Id,
                userId = store.UserId,
                storeName = store.StoreName,
                storeDescription = dto.StoreDescription,
                businessPhone = dto.BusinessPhone,
                businessAddress = dto.BusinessAddress,
                city = dto.City,
                country = dto.Country,
                status = store.Status.ToString(),
                createdAt = store.CreatedAt
            });
        }

        [Authorize(Roles = "Admin")]
        [HttpGet("stores")]
        public async Task<IActionResult> GetStores([FromQuery] string? status = null)
        {
            var query = _context.SellerStores.AsQueryable();

            if (!string.IsNullOrWhiteSpace(status) &&
                Enum.TryParse<SellerStatus>(status, true, out var parsedStatus))
            {
                query = query.Where(s => s.Status == parsedStatus);
            }

            var stores = await query
                .OrderByDescending(s => s.CreatedAt)
                .Select(s => new
                {
                    id = s.Id,
                    userId = s.UserId,
                    storeName = s.StoreName,
                    storeDescription = s.StoreDescription,
                    businessPhone = s.BusinessPhone,
                    businessAddress = s.BusinessAddress,
                    city = s.City,
                    country = s.Country,
                    status = s.Status.ToString(),
                    createdAt = s.CreatedAt
                })
                .ToListAsync();

            return Ok(stores);
        }

        [Authorize(Roles = "Admin")]
        [HttpPut("stores/{id:guid}/approve")]
        public async Task<IActionResult> ApproveStore(Guid id)
        {
            var store = await _context.SellerStores.FindAsync(id);
            if (store == null)
                return NotFound(new { message = "Store not found" });

            store.Status = SellerStatus.Approved;
            await _context.SaveChangesAsync();

            return Ok(new
            {
                message = "Store approved",
                id = store.Id,
                status = store.Status.ToString()
            });
        }

        [Authorize(Roles = "Admin")]
        [HttpPut("stores/{id:guid}/reject")]
        public async Task<IActionResult> RejectStore(Guid id)
        {
            var store = await _context.SellerStores.FindAsync(id);
            if (store == null)
                return NotFound(new { message = "Store not found" });

            store.Status = SellerStatus.Rejected;
            await _context.SaveChangesAsync();

            return Ok(new
            {
                message = "Store rejected",
                id = store.Id,
                status = store.Status.ToString()
            });
        }
    }
}
