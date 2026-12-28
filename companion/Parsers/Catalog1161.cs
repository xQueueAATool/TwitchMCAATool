using System.Reflection;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace McAaCompanion.Parsers;

public sealed class CatalogAdvancement
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("tab")] public string Tab { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("shortName")] public string ShortName { get; set; } = "";
    [JsonPropertyName("frame")] public string Frame { get; set; } = "task";
    [JsonPropertyName("logAliases")] public List<string>? LogAliases { get; set; }
    [JsonPropertyName("criteria")] public List<CatalogCriterion>? Criteria { get; set; }
}

public sealed class CatalogCriterion
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
}

internal sealed class CatalogRoot
{
    [JsonPropertyName("version")] public string Version { get; set; } = "1.16.1";
    [JsonPropertyName("advancements")] public List<CatalogAdvancement> Advancements { get; set; } = new();
}

public sealed class Catalog1161
{
    public static Catalog1161 Instance { get; } = Load();

    public IReadOnlyList<CatalogAdvancement> Advancements { get; }
    public IReadOnlyDictionary<string, CatalogAdvancement> ById { get; }
    public IReadOnlyDictionary<string, string> TitleToId { get; }
    public IReadOnlyDictionary<string, HashSet<string>> ValidCriteriaById { get; }

    private Catalog1161(List<CatalogAdvancement> advancements)
    {
        Advancements = advancements;
        var byId = new Dictionary<string, CatalogAdvancement>(StringComparer.OrdinalIgnoreCase);
        var titleToId = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var criteriaMap = new Dictionary<string, HashSet<string>>(StringComparer.OrdinalIgnoreCase);

        foreach (var adv in advancements)
        {
            byId[adv.Id] = adv;
            titleToId[NormalizeTitle(adv.Name)] = adv.Id;
            if (adv.LogAliases != null)
            {
                foreach (var alias in adv.LogAliases)
                {
                    titleToId[NormalizeTitle(alias)] = adv.Id;
                }
            }

            if (adv.Criteria != null && adv.Criteria.Count > 0)
            {
                criteriaMap[adv.Id] = adv.Criteria
                    .Select(c => c.Id)
                    .ToHashSet(StringComparer.OrdinalIgnoreCase);
            }
        }

        ById = byId;
        TitleToId = titleToId;
        ValidCriteriaById = criteriaMap;
    }

    public static string NormalizeTitle(string title) =>
        title.Replace('\u00A0', ' ').Trim();

    public bool TryResolveByLogTitle(string title, out CatalogAdvancement advancement)
    {
        if (TitleToId.TryGetValue(NormalizeTitle(title), out var id) && ById.TryGetValue(id, out var found))
        {
            advancement = found;
            return true;
        }
        advancement = null!;
        return false;
    }

    private static Catalog1161 Load()
    {
        var asm = Assembly.GetExecutingAssembly();
        using var stream = asm.GetManifestResourceStream("McAaCompanion.aa-1.16.1-data.json")
            ?? throw new InvalidOperationException("Embedded resource McAaCompanion.aa-1.16.1-data.json not found.");
        var root = JsonSerializer.Deserialize<CatalogRoot>(stream)
            ?? throw new InvalidOperationException("Failed to deserialize aa-1.16.1-data.json.");
        return new Catalog1161(root.Advancements);
    }
}
