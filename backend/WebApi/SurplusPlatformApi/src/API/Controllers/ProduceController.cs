using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class ProduceController : ControllerBase
    {
        [HttpPost]
        public IActionResult AddProduce([FromBody] AddProduceRequest request)
        {
            return Created("", new { message = "Produce added (skeleton)" });
        }

        [HttpGet]
        public IActionResult GetNearby([FromQuery] double radiusKm)
        {
            return Ok(new { message = "Nearby produce (skeleton)" });
        }
    }
}
