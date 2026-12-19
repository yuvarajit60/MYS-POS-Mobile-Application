namespace AMSEL.MobileApi.Data.Dto;

public record CustomerRateSetupDto(
    int CustomerRateSetupId,
    int CustomerId,
    string CustomerName,
    int ProductId,
    string ProductName,
    decimal Mrp,
    decimal Rate,
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate);

public record UpsertCustomerRateSetupRequest(
    int CustomerId,
    int ProductId,
    decimal Rate,
    decimal? DiscountPercentage,
    DateTime StartDate,
    DateTime? EndDate);
