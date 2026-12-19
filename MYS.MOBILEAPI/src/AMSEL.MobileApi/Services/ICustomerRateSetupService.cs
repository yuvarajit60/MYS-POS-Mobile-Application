using AMSEL.MobileApi.Data;
using AMSEL.MobileApi.Data.Dto;
using Dapper;

namespace AMSEL.MobileApi.Services;

public interface ICustomerRateSetupService
{
    Task<IReadOnlyList<CustomerRateSetupRowDto>> SearchAllAsync(int customerId, string? search);
    Task<CustomerRateSetupRowDto> UpsertAsync(int customerId, int productId, UpsertCustomerRateSetupRowRequest request, int userId);
}

/// <summary>
/// Per-customer override of RateSetupService's general price list — exactly
/// one row per (CustomerId, ProductId) in dbo.CUSTOMER_RATE_SETUP, same
/// bulk-grid-of-every-product editing shape and Active=STATUS mapping. See
/// RateSetupService for the full rationale.
/// </summary>
public class CustomerRateSetupService : ICustomerRateSetupService
{
    private record ProductMrpName(decimal Mrp, string ProductName);

    private readonly ISqlConnectionFactory _connectionFactory;

    public CustomerRateSetupService(ISqlConnectionFactory connectionFactory)
    {
        _connectionFactory = connectionFactory;
    }

    public async Task<IReadOnlyList<CustomerRateSetupRowDto>> SearchAllAsync(int customerId, string? search)
    {
        using var connection = _connectionFactory.CreateConnection();
        var like = $"%{search}%";
        var rows = await connection.QueryAsync<CustomerRateSetupRowDto>(
            """
            SELECT P.PRODUCTID AS ProductId, P.PRODUCTNAME AS ProductName, P.MRP AS Mrp,
                   CRS.DISCOUNTPERCENTAGE AS DiscountPercentage,
                   COALESCE(CRS.RATE, P.MRP) AS Rate,
                   COALESCE(CRS.STARTDATE, CAST(GETDATE() AS DATE)) AS StartDate,
                   CRS.ENDDATE AS EndDate,
                   CAST(ISNULL(CRS.STATUS, 0) AS BIT) AS Active
            FROM PRODUCT P
            LEFT JOIN CUSTOMER_RATE_SETUP CRS ON CRS.PRODUCTID = P.PRODUCTID AND CRS.CUSTOMERID = @CustomerId
            WHERE P.STATUS = 1
              AND (@Search IS NULL OR P.PRODUCTNAME LIKE @Like)
            ORDER BY P.PRODUCTNAME
            """,
            new { CustomerId = customerId, Search = search, Like = like });

        return rows.ToList();
    }

    public async Task<CustomerRateSetupRowDto> UpsertAsync(int customerId, int productId, UpsertCustomerRateSetupRowRequest request, int userId)
    {
        using var connection = _connectionFactory.CreateConnection();
        await connection.OpenAsync();
        using var transaction = connection.BeginTransaction();

        var product = await connection.QueryFirstOrDefaultAsync<ProductMrpName>(
            "SELECT MRP, PRODUCTNAME FROM PRODUCT WHERE PRODUCTID = @ProductId", new { ProductId = productId }, transaction);
        if (product is null)
            throw new InvalidOperationException($"Product {productId} was not found.");

        var rate = request.DiscountPercentage is { } discount ? product.Mrp * (1 - discount / 100m) : product.Mrp;

        var existingId = await connection.ExecuteScalarAsync<int?>(
            "SELECT CUSTOMERRATESETUPID FROM CUSTOMER_RATE_SETUP WHERE CUSTOMERID = @CustomerId AND PRODUCTID = @ProductId",
            new { CustomerId = customerId, ProductId = productId }, transaction);

        if (existingId is null)
        {
            await connection.ExecuteAsync(
                """
                INSERT INTO CUSTOMER_RATE_SETUP
                    (CUSTOMERID, PRODUCTID, RATE, DISCOUNTPERCENTAGE, STARTDATE, ENDDATE, STATUS, CREATEDUSERID, CREATEDDATETIME)
                VALUES
                    (@CustomerId, @ProductId, @Rate, @DiscountPercentage, @StartDate, @EndDate, @Active, @UserId, GETDATE())
                """,
                new { CustomerId = customerId, ProductId = productId, Rate = rate, request.DiscountPercentage, request.StartDate, request.EndDate, request.Active, UserId = userId },
                transaction);
        }
        else
        {
            await connection.ExecuteAsync(
                """
                UPDATE CUSTOMER_RATE_SETUP
                SET RATE = @Rate, DISCOUNTPERCENTAGE = @DiscountPercentage, STARTDATE = @StartDate, ENDDATE = @EndDate,
                    STATUS = @Active, MODIFIEDUSERID = @UserId, MODIFIEDDATETIME = GETDATE()
                WHERE CUSTOMERRATESETUPID = @CustomerRateSetupId
                """,
                new { CustomerRateSetupId = existingId, Rate = rate, request.DiscountPercentage, request.StartDate, request.EndDate, request.Active, UserId = userId },
                transaction);
        }

        transaction.Commit();

        return new CustomerRateSetupRowDto(productId, product.ProductName, product.Mrp, request.DiscountPercentage, rate, request.StartDate, request.EndDate, request.Active);
    }
}
