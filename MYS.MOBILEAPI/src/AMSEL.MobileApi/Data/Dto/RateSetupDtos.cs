namespace AMSEL.MobileApi.Data.Dto;

/// <summary>One row per product — Rate is always derived server-side from Mrp/DiscountPercentage, never posted by the client.</summary>
public record RateSetupRowDto(
    int ProductId,
    string ProductName,
    decimal Mrp,
    decimal? DiscountPercentage,
    decimal Rate,
    DateTime StartDate,
    DateTime? EndDate,
    bool Active);

public record UpsertRateSetupRowRequest(
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate,
    bool Active);
