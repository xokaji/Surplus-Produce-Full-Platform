namespace SurplusPlatformApi.src.Application.DTOs
{
    public class AgentDecisionRequest
    {
        public string ProduceType { get; set; }
        public double Quantity { get; set; }
        public int DaysToExpiry { get; set; }
        public string Location { get; set; }
    }
}
