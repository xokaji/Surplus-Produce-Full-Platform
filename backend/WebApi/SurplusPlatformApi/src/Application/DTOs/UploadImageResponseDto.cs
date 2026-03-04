namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UploadImageResponseDto
    {
        public string Url { get; set; } = string.Empty;
        public string RelativePath { get; set; } = string.Empty;
        public string Purpose { get; set; } = string.Empty;
        public long SizeBytes { get; set; }
    }
}
