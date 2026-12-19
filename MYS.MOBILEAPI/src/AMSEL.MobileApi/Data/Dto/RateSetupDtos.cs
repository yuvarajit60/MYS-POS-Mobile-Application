namespace AMSEL.MobileApi.Data.Dto;

public record RateSetupDto(
    int RateSetupId,
    int ProductId,
    string ProductName,
    decimal Mrp,
    decimal Rate,
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate);

public record UpsertRateSetupRequest(
    int ProductId,
    decimal Rate,
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate);
