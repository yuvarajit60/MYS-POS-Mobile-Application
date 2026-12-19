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
    public async Task<ActionResult<IReadOnlyList<RateSetupRowDto>>> SearchAll([FromQuery] string? search)
        => Ok(await _rateSetupService.SearchAllAsync(search));

    [HttpPut("{productId:int}")]
    public async Task<ActionResult<RateSetupRowDto>> Upsert(int productId, UpsertRateSetupRowRequest request)
    {
        try
        {
            return Ok(await _rateSetupService.UpsertAsync(productId, request, User.GetUserId()));
        }
        catch (InvalidOperationException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }
}
