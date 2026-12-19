namespace AMSEL.MobileApi.Data.Dto;

/// <summary>One row per (customer, product) — Rate is always derived server-side from Mrp/DiscountPercentage, never posted by the client.</summary>
public record CustomerRateSetupRowDto(
    int ProductId,
    string ProductName,
    decimal Mrp,
    decimal? DiscountPercentage,
    decimal Rate,
    DateTime StartDate,
    DateTime? EndDate,
    bool Active);

public record UpsertCustomerRateSetupRowRequest(
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate,
    bool Active);
