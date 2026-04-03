using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Utils
{
    public static class ProduceCatalog
    {
        private static readonly List<ProduceCatalogItemDto> Items =
        [
            new() { Name = "Tomato", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Carrot", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Root"] },
            new() { Name = "Potato", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Root"] },
            new() { Name = "Onion", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Root"] },
            new() { Name = "Cabbage", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Leafy"] },
            new() { Name = "Beans", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Cucumber", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Pumpkin", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Okra", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Brinjal", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Leeks", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Leafy"] },
            new() { Name = "Capsicum", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Green Chili", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Beetroot", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Root"] },
            new() { Name = "Radish", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Root"] },
            new() { Name = "Snake Gourd", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Bitter Gourd", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Ridge Gourd", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Gourd"] },
            new() { Name = "Spinach", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Leafy"] },
            new() { Name = "Gotukola", Category = ProduceCategory.Vegetables, SuggestedSubTypes = ["Leafy"] },
            new() { Name = "Banana", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Mango", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Orange", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Citrus"] },
            new() { Name = "Papaya", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Pineapple", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Avocado", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Guava", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Watermelon", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Lime", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Citrus"] },
            new() { Name = "Strawberry", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Berry"] },
            new() { Name = "Apple", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Other"] },
            new() { Name = "Grapes", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Berry"] },
            new() { Name = "Pomegranate", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Other"] },
            new() { Name = "Wood Apple", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Soursop", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Passion Fruit", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Dragon Fruit", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Jackfruit", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Rambutan", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
            new() { Name = "Mangosteen", Category = ProduceCategory.Fruits, SuggestedSubTypes = ["Tropical"] },
        ];

        private static readonly HashSet<string> AllowedSubTypes =
        [
            "Leafy",
            "Root",
            "Gourd",
            "Other",
            "Citrus",
            "Tropical",
            "Berry"
        ];

        public static IReadOnlyList<ProduceCatalogItemDto> GetItems()
            => Items
                .OrderBy(i => i.Category)
                .ThenBy(i => i.Name)
                .ToList();

        public static ProduceCatalogItemDto? FindByName(string name)
            => Items.FirstOrDefault(i =>
                i.Name.Equals(name, StringComparison.OrdinalIgnoreCase));

        public static bool IsValidSubType(string? subType)
        {
            if (string.IsNullOrWhiteSpace(subType))
                return true;

            return AllowedSubTypes.Contains(subType.Trim());
        }
    }
}
