namespace SurplusPlatformApi.src.Domain.Enums
{
    public enum DeliveryStatus
    {
        None = 0,
        PendingAssignment = 1,
        Assigned = 2,
        PickedUp = 3,
        Delivered = 4,
        Cancelled = 5,
        SearchingDriver = 6,
        DriverNotAvailable = 7
    }
}
