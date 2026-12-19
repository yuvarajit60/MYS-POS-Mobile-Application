using AMSEL.MobileApi.Data;
using AMSEL.MobileApi.Data.Dto;
using Dapper;

namespace AMSEL.MobileApi.Services;

public interface ICustomerRateSetupService
{
    Task<IReadOnlyList<CustomerRateSetupDto>> SearchAsync(int customerId, string? search);
    Task<CustomerRateSetupDto?> GetByIdAsync(int customerRateSetupId);
    Task<CustomerRateSetupDto> CreateAsync(UpsertCustomerRateSetupRequest request, int userId);
    Task<CustomerRateSetupDto> UpdateAsync(int customerRateSetupId, UpsertCustomerRateSetupRequest request, int userId);
    Task<bool> DeleteAsync(int customerRateSetupId);
}

public class OverlappingCustomerRateSetupException : Exception
{
    public OverlappingCustomerRateSetupException()
        : base("This customer already has a rate set up for this product for an overlapping period.") { }
}

/// <summary>
/// Per-customer override of RateSetupService's general price list — same
/// date-ranged/overlap-check shape, scoped to (CustomerId, ProductId)
/// instead of just ProductId.
/// </summary>
public class CustomerRateSetupService : ICustomerRateSetupService
{
    private readonly ISqlConnectionFactory _connectionFactory;

    public CustomerRateSetupService(ISqlConnectionFactory connectionFactory)
    {
        _connectionFactory = connectionFactory;
    }

    private const string SelectColumns = """
        SELECT CRS.CUSTOMERRATESETUPID AS CustomerRateSetupId,
               CRS.CUSTOMERID AS CustomerId, C.CUSTOMERNAME AS CustomerName,
               CRS.PRODUCTID AS ProductId, P.PRODUCTNAME AS ProductName, P.MRP AS Mrp,
               CRS.RATE AS Rate, CRS.DISCOUNTPERCENTAGE AS DiscountPercentage,
               CRS.STARTDATE AS StartDate, CRS.ENDDATE AS EndDate
        FROM CUSTOMER_RATE_SETUP CRS
        JOIN CUSTOMER C ON C.CUSTOMERID = CRS.CUSTOMERID
        JOIN PRODUCT P ON P.PRODUCTID = CRS.PRODUCTID
        """;

    public async Task<IReadOnlyList<CustomerRateSetupDto>> SearchAsync(int customerId, string? search)
    {
        using var connection = _connectionFactory.CreateConnection();
        var like = $"%{search}%";
        var rows = await connection.QueryAsync<CustomerRateSetupDto>(
            $"""
            {SelectColumns}
            WHERE CRS.STATUS = 1 AND CRS.CUSTOMERID = @CustomerId
              AND (@Search IS NULL OR P.PRODUCTNAME LIKE @Like)
            ORDER BY P.PRODUCTNAME, CRS.STARTDATE DESC
            """,
            new { CustomerId = customerId, Search = search, Like = like });

        return rows.ToList();
    }

    public async Task<CustomerRateSetupDto?> GetByIdAsync(int customerRateSetupId)
    {
        using var connection = _connectionFactory.CreateConnection();
        return await connection.QueryFirstOrDefaultAsync<CustomerRateSetupDto>(
            $"{SelectColumns}\nWHERE CRS.CUSTOMERRATESETUPID = @CustomerRateSetupId",
            new { CustomerRateSetupId = customerRateSetupId });
    }

    private async Task<bool> OverlappingRateSetupExistsAsync(
        Microsoft.Data.SqlClient.SqlConnection connection, int customerId, int productId,
        DateTime startDate, DateTime? endDate, int? excludingCustomerRateSetupId, Microsoft.Data.SqlClient.SqlTransaction? transaction = null)
    {
        var count = await connection.ExecuteScalarAsync<int>(
            """
            SELECT COUNT(*) FROM CUSTOMER_RATE_SETUP
            WHERE CUSTOMERID = @CustomerId AND PRODUCTID = @ProductId AND STATUS = 1
              AND (@ExcludingCustomerRateSetupId IS NULL OR CUSTOMERRATESETUPID <> @ExcludingCustomerRateSetupId)
              AND STARTDATE <= ISNULL(@EndDate, '9999-12-31')
              AND ISNULL(ENDDATE, '9999-12-31') >= @StartDate
            """,
            new
            {
                CustomerId = customerId,
                ProductId = productId,
                ExcludingCustomerRateSetupId = excludingCustomerRateSetupId,
                StartDate = startDate,
                EndDate = endDate,
            },
            transaction);

        return count > 0;
    }

    public async Task<CustomerRateSetupDto> CreateAsync(UpsertCustomerRateSetupRequest request, int userId)
    {
        using var connection = _connectionFactory.CreateConnection();
        await connection.OpenAsync();
        using var transaction = connection.BeginTransaction();

        if (await OverlappingRateSetupExistsAsync(connection, request.CustomerId, request.ProductId, request.StartDate, request.EndDate, null, transaction))
            throw new OverlappingCustomerRateSetupException();

        var customerRateSetupId = await connection.QuerySingleAsync<int>(
            """
            INSERT INTO CUSTOMER_RATE_SETUP
                (CUSTOMERID, PRODUCTID, RATE, DISCOUNTPERCENTAGE, STARTDATE, ENDDATE, CREATEDUSERID, CREATEDDATETIME)
            OUTPUT INSERTED.CUSTOMERRATESETUPID
            VALUES
                (@CustomerId, @ProductId, @Rate, @DiscountPercentage, @StartDate, @EndDate, @UserId, GETDATE())
            """,
            new { request.CustomerId, request.ProductId, request.Rate, request.DiscountPercentage, request.StartDate, request.EndDate, UserId = userId },
            transaction);

        transaction.Commit();

        return (await GetByIdAsync(customerRateSetupId))!;
    }

    public async Task<CustomerRateSetupDto> UpdateAsync(int customerRateSetupId, UpsertCustomerRateSetupRequest request, int userId)
    {
        using var connection = _connectionFactory.CreateConnection();
        await connection.OpenAsync();
        using var transaction = connection.BeginTransaction();

        if (await OverlappingRateSetupExistsAsync(connection, request.CustomerId, request.ProductId, request.StartDate, request.EndDate, customerRateSetupId, transaction))
            throw new OverlappingCustomerRateSetupException();

        await connection.ExecuteAsync(
            """
            UPDATE CUSTOMER_RATE_SETUP
            SET CUSTOMERID = @CustomerId, PRODUCTID = @ProductId, RATE = @Rate, DISCOUNTPERCENTAGE = @DiscountPercentage,
                STARTDATE = @StartDate, ENDDATE = @EndDate,
                MODIFIEDUSERID = @UserId, MODIFIEDDATETIME = GETDATE()
            WHERE CUSTOMERRATESETUPID = @CustomerRateSetupId
            """,
            new { CustomerRateSetupId = customerRateSetupId, request.CustomerId, request.ProductId, request.Rate, request.DiscountPercentage, request.StartDate, request.EndDate, UserId = userId },
            transaction);

        transaction.Commit();

        return (await GetByIdAsync(customerRateSetupId))!;
    }

    /// <summary>Soft delete (STATUS=0) — keeps the row for audit/history instead of removing it.</summary>
    public async Task<bool> DeleteAsync(int customerRateSetupId)
    {
        using var connection = _connectionFactory.CreateConnection();
        var rowsAffected = await connection.ExecuteAsync(
            "UPDATE CUSTOMER_RATE_SETUP SET STATUS = 0 WHERE CUSTOMERRATESETUPID = @CustomerRateSetupId AND STATUS = 1",
            new { CustomerRateSetupId = customerRateSetupId });

        return rowsAffected > 0;
    }
}
