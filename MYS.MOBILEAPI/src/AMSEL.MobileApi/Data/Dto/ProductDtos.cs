namespace AMSEL.MobileApi.Data.Dto;

public record ProductDto(
    int ProductId,
    string ProductName,
    decimal Mrp,
    decimal Rate,
    decimal SalesCgstPercentage,
    decimal SalesSgstPercentage,
    bool IsMachine);

public record ProductDetailDto(
    int ProductId,
    string ProductName,
    decimal Mrp,
    int ProductGroupId,
    string ProductGroupName,
    int BrandId,
    string BrandName,
    int TypeId,
    string TypeName,
    decimal SalesGstPercentage,
    bool IsMachine);

public record ProductGroupDto(int ProductGroupId, string ProductGroupName);

public record BrandDto(int BrandId, string BrandName);

public record TypeDto(int TypeId, string TypeName);

public record CreateProductRequest(
    string ProductName,
    decimal Mrp,
    int ProductGroupId,
    int BrandId,
    int TypeId,
    decimal SalesGstPercentage,
    bool IsMachine);

public record UpdateProductRequest(
    string ProductName,
    decimal Mrp,
    int ProductGroupId,
    int BrandId,
    int TypeId,
    decimal SalesGstPercentage,
    bool IsMachine);
