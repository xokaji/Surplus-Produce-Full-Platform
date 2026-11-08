using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace SurplusPlatformApi.Migrations
{
    /// <inheritdoc />
    public partial class AddProductionWorkflowEnhancements : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Orders_BuyerUserId",
                table: "Orders");

            migrationBuilder.DropIndex(
                name: "IX_Orders_SellerStoreId",
                table: "Orders");

            migrationBuilder.AddColumn<string>(
                name: "RejectionReason",
                table: "SellerStores",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                table: "Produces",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<DateTime>(
                name: "CompletedAt",
                table: "Orders",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "DriverRating",
                table: "Orders",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PaymentMethod",
                table: "Orders",
                type: "text",
                nullable: false,
                defaultValue: "CashOnDelivery");

            migrationBuilder.AddColumn<string>(
                name: "RejectionReason",
                table: "DriverProfiles",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Status",
                table: "DriverProfiles",
                type: "text",
                nullable: false,
                defaultValue: "Pending");

            migrationBuilder.AddColumn<DateTime>(
                name: "UpdatedAt",
                table: "DriverProfiles",
                type: "timestamp with time zone",
                nullable: false,
                defaultValue: new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified));

            migrationBuilder.Sql(@"
                UPDATE ""DriverProfiles""
                SET ""Status"" = CASE WHEN ""IsApproved"" = TRUE THEN 'Approved' ELSE 'Pending' END,
                    ""UpdatedAt"" = ""CreatedAt"";
            ");

            migrationBuilder.CreateIndex(
                name: "IX_Produces_IsDeleted_VisibilityStatus_ExpiryDate",
                table: "Produces",
                columns: new[] { "IsDeleted", "VisibilityStatus", "ExpiryDate" });

            migrationBuilder.CreateIndex(
                name: "IX_Orders_BuyerUserId_CreatedAt",
                table: "Orders",
                columns: new[] { "BuyerUserId", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_Orders_RequiresAdminReview",
                table: "Orders",
                column: "RequiresAdminReview");

            migrationBuilder.CreateIndex(
                name: "IX_Orders_SellerStoreId_CreatedAt",
                table: "Orders",
                columns: new[] { "SellerStoreId", "CreatedAt" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Produces_IsDeleted_VisibilityStatus_ExpiryDate",
                table: "Produces");

            migrationBuilder.DropIndex(
                name: "IX_Orders_BuyerUserId_CreatedAt",
                table: "Orders");

            migrationBuilder.DropIndex(
                name: "IX_Orders_RequiresAdminReview",
                table: "Orders");

            migrationBuilder.DropIndex(
                name: "IX_Orders_SellerStoreId_CreatedAt",
                table: "Orders");

            migrationBuilder.DropColumn(
                name: "RejectionReason",
                table: "SellerStores");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                table: "Produces");

            migrationBuilder.DropColumn(
                name: "CompletedAt",
                table: "Orders");

            migrationBuilder.DropColumn(
                name: "DriverRating",
                table: "Orders");

            migrationBuilder.DropColumn(
                name: "PaymentMethod",
                table: "Orders");

            migrationBuilder.DropColumn(
                name: "RejectionReason",
                table: "DriverProfiles");

            migrationBuilder.DropColumn(
                name: "Status",
                table: "DriverProfiles");

            migrationBuilder.DropColumn(
                name: "UpdatedAt",
                table: "DriverProfiles");

            migrationBuilder.CreateIndex(
                name: "IX_Orders_BuyerUserId",
                table: "Orders",
                column: "BuyerUserId");

            migrationBuilder.CreateIndex(
                name: "IX_Orders_SellerStoreId",
                table: "Orders",
                column: "SellerStoreId");
        }
    }
}
