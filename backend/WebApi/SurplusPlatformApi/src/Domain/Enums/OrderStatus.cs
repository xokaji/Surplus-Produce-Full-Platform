namespace SurplusPlatformApi.src.Domain.Enums
{
    public enum OrderStatus
    {
        Pending = 0,
        Accepted = 1,
        Rejected = 2,
        Completed = 3,

        // Delivery flow
        Dispatched = 4,
        Delivered = 5,

        // Pickup flow
        ReadyForPickup = 6,
        PickedUp = 7,

        // New delivery workflow (v2)
        PendingSellerConfirmation = 8,
        SellerConfirmed = 9,
        Cancelled = 10
    }
}
