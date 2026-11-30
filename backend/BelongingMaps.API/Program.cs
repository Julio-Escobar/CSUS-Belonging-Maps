using Microsoft.EntityFrameworkCore;
using BelongingMaps.API.Data;
using BelongingMaps.API.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

// Recovery emails go through Azure Communication Services when Email:AcsEndpoint
// and Email:Sender are set (they are on the Azure web app). Otherwise emails
// are skipped, which is what local dev and the tests use.
var acsEndpoint = builder.Configuration["Email:AcsEndpoint"];
var emailSender = builder.Configuration["Email:Sender"];
if (!string.IsNullOrWhiteSpace(acsEndpoint) && !string.IsNullOrWhiteSpace(emailSender))
    builder.Services.AddSingleton<IEmailSender>(new AcsEmailSender(acsEndpoint, emailSender));
else
    builder.Services.AddSingleton<IEmailSender, NoOpEmailSender>();

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    var xmlFile = $"{System.Reflection.Assembly.GetExecutingAssembly().GetName().Name}.xml";
    options.IncludeXmlComments(Path.Combine(AppContext.BaseDirectory, xmlFile));
});

var app = builder.Build();

// Swagger is on in Development, and on the deployed server when
// Swagger:Enabled is true so the team can use the docs page there.
if (app.Environment.IsDevelopment() || app.Configuration.GetValue<bool>("Swagger:Enabled"))
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    try
    {
        db.Database.Migrate();
        DbSeeder.SeedAdmin(db);
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(ex, "Migration/admin seeding skipped: database unavailable.");
    }
}

app.MapControllers();

app.Run();

// Lets the test project start the API with WebApplicationFactory.
public partial class Program { }
