using AMSEL.MobileApi.Data;
using AMSEL.MobileApi.Data.Dto;
using Dapper;

namespace AMSEL.MobileApi.Services;

public interface IRateSetupService
{
    Task<IReadOnlyList<RateSetupDto>> SearchAsync(string? search);
    Task<RateSetupDto?> GetByIdAsync(int rateSetupId);
    Task<RateSetupDto> CreateAsync(UpsertRateSetupRequest request, int userId);
    Task<RateSetupDto> UpdateAsync(int rateSetupId, UpsertRateSetupRequest request, int userId);
    Task<bool> DeleteAsync(int rateSetupId);
}

public class OverlappingRateSetupException : Exception
{
    public OverlappingRateSetupException()
        : base("This product already has a rate set up for an overlapping period.") { }
}

/// <summary>
/// General (all-customers) selling-price list, one row per product per
/// date range. Mirrors EmployeeVehicleMappingService's overlap-check
/// pattern (see OverlappingRateSetupExistsAsync) instead of a filtered
/// unique index, so the same product can have a scheduled future rate
/// alongside its current one. RATE is always the final effective price;
/// DISCOUNTPERCENTAGE is optional/informational only (the client uses it to
/// auto-fill Rate from the product's MRP), never re-applied here.
/// </summary>
public class RateSetupService : IRateSetupService
{
    private readonly ISqlConnectionFactory _connectionFactory;

    public RateSetupService(ISqlConnectionFactory connectionFactory)
    {
        _connectionFactory = connectionFactory;
    }

    private const string SelectColumns = """
        SELECT RS.RATESETUPID AS RateSetupId, RS.PRODUCTID AS ProductId, P.PRODUCTNAME AS ProductName, P.MRP AS Mrp,
               RS.RATE AS Rate, RS.DISCOUNTPERCENTAGE AS DiscountPercentage,
               RS.STARTDATE AS StartDate, RS.ENDDATE AS EndDate
        FROM PRODUCT_RATE_SETUP RS
        JOIN PRODUCT P ON P.PRODUCTID = RS.PRODUCTID
        """;

    public async Task<IReadOnlyList<RateSetupDto>> SearchAsync(string? search)
    {
        using var connection = _connectionFactory.CreateConnection();
        var like = $"%{search}%";
        var rows = await connection.QueryAsync<RateSetupDto>(
            $"""
            {SelectColumns}
            WHERE RS.STATUS = 1
              AND (@Search IS NULL OR P.PRODUCTNAME LIKE @Like)
            ORDER BY P.PRODUCTNAME, RS.STARTDATE DESC
            """,
            new { Search = search, Like = like });

        return rows.ToList();
    }

    public async Task<RateSetupDto?> GetByIdAsync(int rateSetupId)
    {
        using var connection = _connectionFactory.CreateConnection();
        return await connection.QueryFirstOrDefaultAsync<RateSetupDto>(
            $"{SelectColumns}\nWHERE RS.RATESETUPID = @RateSetupId",
            new { RateSetupId = rateSetupId });
    }

    /// <summary>Standard interval-overlap test, NULL end treated as "ongoing" (far-future sentinel) — same as EmployeeVehicleMappingService.</summary>
    private async Task<bool> OverlappingRateSetupExistsAsync(
        Microsoft.Data.SqlClient.SqlConnection connection, int productId,
        DateTime startDate, DateTime? endDate, int? excludingRateSetupId, Microsoft.Data.SqlClient.SqlTransaction? transaction = null)
    {
        var count = await connection.ExecuteScalarAsync<int>(
            """
            SELECT COUNT(*) FROM PRODUCT_RATE_SETUP
            WHERE PRODUCTID = @ProductId AND STATUS = 1
              AND (@ExcludingRateSetupId IS NULL OR RATESETUPID <> @ExcludingRateSetupId)
              AND STARTDATE <= ISNULL(@EndDate, '9999-12-31')
              AND ISNULL(ENDDATE, '9999-12-31') >= @StartDate
            """,
            new
            {
                ProductId = productId,
                ExcludingRateSetupId = excludingRateSetupId,
                StartDate = startDate,
                EndDate = endDate,
            },
            transaction);

        return count > 0;
    }

    public async Task<RateSetupDto> CreateAsync(UpsertRateSetupRequest request, int userId)
    {
        using var connection = _connectionFactory.CreateConnection();
        await connection.OpenAsync();
        using var transaction = connection.BeginTransaction();

        if (await OverlappingRateSetupExistsAsync(connection, request.ProductId, request.StartDate, request.EndDate, null, transaction))
            throw new OverlappingRateSetupException();

        var rateSetupId = await connection.QuerySingleAsync<int>(
            """
            INSERT INTO PRODUCT_RATE_SETUP
                (PRODUCTID, RATE, DISCOUNTPERCENTAGE, STARTDATE, ENDDATE, CREATEDUSERID, CREATEDDATETIME)
            OUTPUT INSERTED.RATESETUPID
            VALUES
                (@ProductId, @Rate, @DiscountPercentage, @StartDate, @EndDate, @UserId, GETDATE())
            """,
            new { request.ProductId, request.Rate, request.DiscountPercentage, request.StartDate, request.EndDate, UserId = userId },
            transaction);

        transaction.Commit();

        return (await GetByIdAsync(rateSetupId))!;
    }

    public async Task<RateSetupDto> UpdateAsync(int rateSetupId, UpsertRateSetupRequest request, int userId)
    {
        using var connection = _connectionFactory.CreateConnection();
        await connection.OpenAsync();
        using var transaction = connection.BeginTransaction();

        if (await OverlappingRateSetupExistsAsync(connection, request.ProductId, request.StartDate, request.EndDate, rateSetupId, transaction))
            throw new OverlappingRateSetupException();

        await connection.ExecuteAsync(
            """
            UPDATE PRODUCT_RATE_SETUP
            SET PRODUCTID = @ProductId, RATE = @Rate, DISCOUNTPERCENTAGE = @DiscountPercentage,
                STARTDATE = @StartDate, ENDDATE = @EndDate,
                MODIFIEDUSERID = @UserId, MODIFIEDDATETIME = GETDATE()
            WHERE RATESETUPID = @RateSetupId
            """,
            new { RateSetupId = rateSetupId, request.ProductId, request.Rate, request.DiscountPercentage, request.StartDate, request.EndDate, UserId = userId },
            transaction);

        transaction.Commit();

        return (await GetByIdAsync(rateSetupId))!;
    }

    /// <summary>Soft delete (STATUS=0) — keeps the row for audit/history instead of removing it.</summary>
    public async Task<bool> DeleteAsync(int rateSetupId)
    {
        using var connection = _connectionFactory.CreateConnection();
        var rowsAffected = await connection.ExecuteAsync(
            "UPDATE PRODUCT_RATE_SETUP SET STATUS = 0 WHERE RATESETUPID = @RateSetupId AND STATUS = 1",
            new { RateSetupId = rateSetupId });

        return rowsAffected > 0;
    }
}
