using SurplusPlatformApi.src.Application.Interfaces;

namespace SurplusPlatformApi.src.Application.Agents
{
    public class NotificationAgent :IAgent<string, bool>
    {
        public async Task<bool> ExecuteAsync(string message)
        {
            // Simulate sending a notification (e.g., email, SMS)
            Console.WriteLine($"Notification sent: {message}");
            return await Task.FromResult(true);
        }
    }
}
