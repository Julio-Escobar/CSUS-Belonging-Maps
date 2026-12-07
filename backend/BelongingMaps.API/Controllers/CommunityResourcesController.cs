using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using BelongingMaps.API.Data;
using BelongingMaps.API.Models;
using System.Linq;

namespace BelongingMaps.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class CommunityResourcesController : ControllerBase
    {
        private readonly AppDbContext _context;

        public CommunityResourcesController(AppDbContext context)
        {
            _context = context;
        }

        [HttpGet]
        public IActionResult GetCommunityResources()
        {
            return Ok(_context.CommunityResources.OrderBy(r => r.Id).ToList());
        }

        [HttpGet("{id}")]
        public IActionResult GetCommunityResource(int id)
        {
            var resource = _context.CommunityResources.FirstOrDefault(r => r.Id == id);
            if (resource == null)
                return NotFound();

            return Ok(resource);
        }

        [Authorize(Roles = "Admin")]
        [HttpPost]
        public IActionResult AddCommunityResource([FromBody] CommunityResource resource)
        {
            resource.Id = 0;
            resource.Link = NormalizeLink(resource.Link);
            if (!ImageStore.IsValidReference(_context, resource.ImageId))
                return BadRequest("imageId does not match an uploaded image.");

            _context.CommunityResources.Add(resource);
            _context.SaveChanges();
            return CreatedAtAction(nameof(GetCommunityResource), new { id = resource.Id }, resource);
        }

        [Authorize(Roles = "Admin")]
        [HttpPut("{id}")]
        public IActionResult EditCommunityResource(int id, [FromBody] CommunityResource updated)
        {
            var resource = _context.CommunityResources.FirstOrDefault(r => r.Id == id);
            if (resource == null)
                return NotFound();

            if (!ImageStore.IsValidReference(_context, updated.ImageId))
                return BadRequest("imageId does not match an uploaded image.");

            // The old image is no longer used once it's replaced or removed.
            if (resource.ImageId != updated.ImageId)
                ImageStore.Remove(_context, resource.ImageId);

            resource.Title = updated.Title;
            resource.Category = updated.Category;
            resource.Description = updated.Description;
            resource.IconKey = updated.IconKey;
            resource.ImageId = updated.ImageId;
            resource.Link = NormalizeLink(updated.Link);
            _context.SaveChanges();

            return Ok(resource);
        }

        [Authorize(Roles = "Admin")]
        [HttpDelete("{id}")]
        public IActionResult DeleteCommunityResource(int id)
        {
            var resource = _context.CommunityResources.FirstOrDefault(r => r.Id == id);
            if (resource == null)
                return NotFound();

            ImageStore.Remove(_context, resource.ImageId);
            _context.CommunityResources.Remove(resource);
            _context.SaveChanges();

            return NoContent();
        }

        /// <summary>Stores blank links as null so the API only returns real links.</summary>
        private static string? NormalizeLink(string? link)
            => string.IsNullOrWhiteSpace(link) ? null : link.Trim();
    }
}
