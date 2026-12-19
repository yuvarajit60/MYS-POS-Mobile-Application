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
    public async Task<ActionResult<IReadOnlyList<CustomerRateSetupDto>>> Search([FromQuery] int customerId, [FromQuery] string? search)
        => Ok(await _customerRateSetupService.SearchAsync(customerId, search));

    [HttpGet("{customerRateSetupId:int}")]
    public async Task<ActionResult<CustomerRateSetupDto>> GetById(int customerRateSetupId)
    {
        var rateSetup = await _customerRateSetupService.GetByIdAsync(customerRateSetupId);
        return rateSetup is null ? NotFound() : Ok(rateSetup);
    }

    [HttpPost]
    public async Task<ActionResult<CustomerRateSetupDto>> Create(UpsertCustomerRateSetupRequest request)
    {
        try
        {
            return Ok(await _customerRateSetupService.CreateAsync(request, User.GetUserId()));
        }
        catch (OverlappingCustomerRateSetupException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPut("{customerRateSetupId:int}")]
    public async Task<ActionResult<CustomerRateSetupDto>> Update(int customerRateSetupId, UpsertCustomerRateSetupRequest request)
    {
        try
        {
            return Ok(await _customerRateSetupService.UpdateAsync(customerRateSetupId, request, User.GetUserId()));
        }
        catch (OverlappingCustomerRateSetupException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpDelete("{customerRateSetupId:int}")]
    public async Task<IActionResult> Delete(int customerRateSetupId)
    {
        var deleted = await _customerRateSetupService.DeleteAsync(customerRateSetupId);
        return deleted ? NoContent() : NotFound();
    }
}
