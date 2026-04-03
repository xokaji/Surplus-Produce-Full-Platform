using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class ProduceCatalogItemDto
    {
        public string Name { get; set; } = string.Empty;

        public ProduceCategory Category { get; set; }

        public string[] SuggestedSubTypes { get; set; } = Array.Empty<string>();
    }
}
