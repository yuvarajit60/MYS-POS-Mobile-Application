using AMSEL.MobileApi.Auth;
using AMSEL.MobileApi.Data.Dto;
using AMSEL.MobileApi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AMSEL.MobileApi.Controllers;

[ApiController]
[Authorize]
[Route("api/rate-setup")]
public class RateSetupController : ControllerBase
{
    private readonly IRateSetupService _rateSetupService;

    public RateSetupController(IRateSetupService rateSetupService)
    {
        _rateSetupService = rateSetupService;
    }

    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<RateSetupDto>>> Search([FromQuery] string? search)
        => Ok(await _rateSetupService.SearchAsync(search));

    [HttpGet("{rateSetupId:int}")]
    public async Task<ActionResult<RateSetupDto>> GetById(int rateSetupId)
    {
        var rateSetup = await _rateSetupService.GetByIdAsync(rateSetupId);
        return rateSetup is null ? NotFound() : Ok(rateSetup);
    }

    [HttpPost]
    public async Task<ActionResult<RateSetupDto>> Create(UpsertRateSetupRequest request)
    {
        try
        {
            return Ok(await _rateSetupService.CreateAsync(request, User.GetUserId()));
        }
        catch (OverlappingRateSetupException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPut("{rateSetupId:int}")]
    public async Task<ActionResult<RateSetupDto>> Update(int rateSetupId, UpsertRateSetupRequest request)
    {
        try
        {
            return Ok(await _rateSetupService.UpdateAsync(rateSetupId, request, User.GetUserId()));
        }
        catch (OverlappingRateSetupException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpDelete("{rateSetupId:int}")]
    public async Task<IActionResult> Delete(int rateSetupId)
    {
        var deleted = await _rateSetupService.DeleteAsync(rateSetupId);
        return deleted ? NoContent() : NotFound();
    }
}
