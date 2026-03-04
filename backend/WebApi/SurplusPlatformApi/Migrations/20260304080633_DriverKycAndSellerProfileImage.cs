using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace SurplusPlatformApi.Migrations
{
    /// <inheritdoc />
    public partial class DriverKycAndSellerProfileImage : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "NIC",
                table: "DriverProfiles");

            migrationBuilder.AddColumn<string>(
                name: "VehicleImageUrl",
                table: "DriverProfiles",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "NicBackImageUrl",
                table: "DriverProfiles",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "NicFrontImageUrl",
                table: "DriverProfiles",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<int>(
                name: "VehicleYear",
                table: "DriverProfiles",
                type: "integer",
                nullable: false,
                defaultValue: 0);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "NicBackImageUrl",
                table: "DriverProfiles");

            migrationBuilder.DropColumn(
                name: "NicFrontImageUrl",
                table: "DriverProfiles");

            migrationBuilder.DropColumn(
                name: "VehicleYear",
                table: "DriverProfiles");

            migrationBuilder.DropColumn(
                name: "VehicleImageUrl",
                table: "DriverProfiles");

            migrationBuilder.AddColumn<string>(
                name: "NIC",
                table: "DriverProfiles",
                type: "text",
                nullable: false,
                defaultValue: "");
        }
    }
}
