using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.Interfaces;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/marketplace")]
    [ApiController]
    public class MarketplaceController : ControllerBase
    {
        private readonly IAdminService _adminService;

        public MarketplaceController(IAdminService adminService)
        {
            _adminService = adminService;
        }

        [AllowAnonymous]
        [HttpGet("shop-banners")]
        public async Task<IActionResult> GetShopBanners()
        {
            return Ok(await _adminService.GetShopBannersAsync(activeOnly: true));
        }
    }
}
