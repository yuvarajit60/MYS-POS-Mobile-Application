using AMSEL.MobileApi.Data;
using AMSEL.MobileApi.Data.Dto;
using Dapper;

namespace AMSEL.MobileApi.Services;

public interface IRateSetupService
{
    Task<IReadOnlyList<RateSetupRowDto>> SearchAllAsync(string? search);
    Task<RateSetupRowDto> UpsertAsync(int productId, UpsertRateSetupRowRequest request, int userId);
}

/// <summary>
/// General (all-customers) selling-price list — exactly one row per
/// product in dbo.PRODUCT_RATE_SETUP, edited as a bulk grid (every product
/// listed, whether or not it has a row yet) rather than one-at-a-time
/// create/edit forms. RATE is always derived from the product's MRP and
/// DISCOUNTPERCENTAGE server-side (MRP x (1 - discount% / 100), or MRP
/// itself when no discount is set) — never posted by the client. The
/// Active checkbox in the grid is literally STATUS: unticking it doesn't
/// delete the row, it just excludes it from ProductService.SearchAsync's
/// resolution (STATUS = 1 required there), so re-ticking it later restores
/// the same discount/dates without re-entering them. STARTDATE/ENDDATE are
/// still enforced at resolution time alongside STATUS (see
/// ProductService.SearchAsync), so a row can be Active but not yet/no
/// longer within its date range.
/// </summary>
public class RateSetupService : IRateSetupService
{
    private record ProductMrpName(decimal Mrp, string ProductName);

    private readonly ISqlConnectionFactory _connectionFactory;

    public RateSetupService(ISqlConnectionFactory connectionFactory)
    {
        _connectionFactory = connectionFactory;
    }

    public async Task<IReadOnlyList<RateSetupRowDto>> SearchAllAsync(string? search)
    {
        using var connection = _connectionFactory.CreateConnection();
        var like = $"%{search}%";
        var rows = await connection.QueryAsync<RateSetupRowDto>(
            """
            SELECT P.PRODUCTID AS ProductId, P.PRODUCTNAME AS ProductName, P.MRP AS Mrp,
                   RS.DISCOUNTPERCENTAGE AS DiscountPercentage,
                   COALESCE(RS.RATE, P.MRP) AS Rate,
                   COALESCE(RS.STARTDATE, CAST(GETDATE() AS DATE)) AS StartDate,
                   RS.ENDDATE AS EndDate,
                   CAST(ISNULL(RS.STATUS, 0) AS BIT) AS Active
            FROM PRODUCT P
            LEFT JOIN PRODUCT_RATE_SETUP RS ON RS.PRODUCTID = P.PRODUCTID
            WHERE P.STATUS = 1
              AND (@Search IS NULL OR P.PRODUCTNAME LIKE @Like)
            ORDER BY P.PRODUCTNAME
            """,
            new { Search = search, Like = like });

        return rows.ToList();
    }

    public async Task<RateSetupRowDto> UpsertAsync(int productId, UpsertRateSetupRowRequest request, int userId)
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
            "SELECT RATESETUPID FROM PRODUCT_RATE_SETUP WHERE PRODUCTID = @ProductId", new { ProductId = productId }, transaction);

        if (existingId is null)
        {
            await connection.ExecuteAsync(
                """
                INSERT INTO PRODUCT_RATE_SETUP
                    (PRODUCTID, RATE, DISCOUNTPERCENTAGE, STARTDATE, ENDDATE, STATUS, CREATEDUSERID, CREATEDDATETIME)
                VALUES
                    (@ProductId, @Rate, @DiscountPercentage, @StartDate, @EndDate, @Active, @UserId, GETDATE())
                """,
                new { ProductId = productId, Rate = rate, request.DiscountPercentage, request.StartDate, request.EndDate, request.Active, UserId = userId },
                transaction);
        }
        else
        {
            await connection.ExecuteAsync(
                """
                UPDATE PRODUCT_RATE_SETUP
                SET RATE = @Rate, DISCOUNTPERCENTAGE = @DiscountPercentage, STARTDATE = @StartDate, ENDDATE = @EndDate,
                    STATUS = @Active, MODIFIEDUSERID = @UserId, MODIFIEDDATETIME = GETDATE()
                WHERE RATESETUPID = @RateSetupId
                """,
                new { RateSetupId = existingId, Rate = rate, request.DiscountPercentage, request.StartDate, request.EndDate, request.Active, UserId = userId },
                transaction);
        }

        transaction.Commit();

        return new RateSetupRowDto(productId, product.ProductName, product.Mrp, request.DiscountPercentage, rate, request.StartDate, request.EndDate, request.Active);
    }
}
