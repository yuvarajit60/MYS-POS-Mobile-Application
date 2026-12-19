using AMSEL.MobileApi.Auth;
using AMSEL.MobileApi.Data.Dto;
using AMSEL.MobileApi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AMSEL.MobileApi.Controllers;

[ApiController]
[Authorize]
[Route("api/customer-rate-setup")]
public class CustomerRateSetupController : ControllerBase
{
    private readonly ICustomerRateSetupService _customerRateSetupService;

    public CustomerRateSetupController(ICustomerRateSetupService customerRateSetupService)
    {
        _customerRateSetupService = customerRateSetupService;
    }

    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<CustomerRateSetupRowDto>>> SearchAll([FromQuery] int customerId, [FromQuery] string? search)
        => Ok(await _customerRateSetupService.SearchAllAsync(customerId, search));

    [HttpPut("{customerId:int}/{productId:int}")]
    public async Task<ActionResult<CustomerRateSetupRowDto>> Upsert(int customerId, int productId, UpsertCustomerRateSetupRowRequest request)
    {
        try
        {
            return Ok(await _customerRateSetupService.UpsertAsync(customerId, productId, request, User.GetUserId()));
        }
        catch (InvalidOperationException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }
}
