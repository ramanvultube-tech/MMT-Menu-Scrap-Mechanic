using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

public sealed class PlaytestTileReferences
{
    public sealed class ElevatorHint { public string Tag; public int X; public int Y; }
    public sealed class PrefabHint { public string Path; public int X; public int Y; }
    public readonly List<ElevatorHint> ElevatorHints = new List<ElevatorHint>();
    public readonly List<PrefabHint> PrefabHints = new List<PrefabHint>();
    private static readonly Regex ElevatorTag = new Regex(@"UNDERGROUND_ELEVATOR_[A-Z0-9_]+", RegexOptions.CultureInvariant);
    private static string BoundedTag(byte[] bytes, Match match, int minimum = 8) {
        // Strings in tile/prefab streams carry a length. The following field
        // can begin with an ASCII digit, which is not part of the tag itself.
        foreach (int width in new int[] { 4, 2, 1 }) {
            if (match.Index < width) continue;
            for (int endian = 0; endian < 2; endian++) {
                long length = 0;
                for (int j = 0; j < width; j++) {
                    int at = match.Index - width + (endian == 0 ? j : width - 1 - j);
                    length = (length << 8) | bytes[at];
                }
                if (length >= minimum && length <= match.Length) return match.Value.Substring(0, (int)length);
            }
        }
        return match.Value;
    }
    private void ReadElevatorHints(byte[] bytes, int x, int y)
    {
        foreach (string tag in GetElevatorTags(bytes))
            if (!ElevatorHints.Exists(h => h.X == x && h.Y == y && h.Tag == tag))
                ElevatorHints.Add(new ElevatorHint { Tag = tag, X = x, Y = y });
    }
    public static string[] GetElevatorTags(byte[] bytes) {
        var tags = new HashSet<string>(); bool area = false, connection = false;
        foreach (Match m in ElevatorTag.Matches(Encoding.ASCII.GetString(bytes))) {
            string value = BoundedTag(bytes, m);
            if (value == "UNDERGROUND_ELEVATOR_AREA") area = true;
            else if (!value.EndsWith("_AREA", StringComparison.Ordinal)) { tags.Add(value); connection = true; }
        }
        foreach (Match m in Regex.Matches(Encoding.ASCII.GetString(bytes), @"\b[A-Z][A-Z0-9_]*_(?:TELEPORT|PORTAL)")) {
            string value = BoundedTag(bytes, m);
            if (value.EndsWith("_TELEPORT",StringComparison.Ordinal) || value.EndsWith("_PORTAL",StringComparison.Ordinal)) {
                area = true; tags.Add("MMT_AREA_TAG:" + value);
            }
        }
        if (area && !connection) tags.Add("MMT_UNTAGGED");
        var result = new string[tags.Count]; tags.CopyTo(result); return result;
    }
    private void ReadHintSection(byte[] tile, int descriptor, long headerEnd, int x, int y)
    {
        int count = BitConverter.ToInt32(tile, descriptor);
        int offset = BitConverter.ToInt32(tile, descriptor + 4);
        int packed = BitConverter.ToInt32(tile, descriptor + 8);
        int decoded = BitConverter.ToInt32(tile, descriptor + 12);
        if (count <= 0 || offset < headerEnd || packed <= 0 || decoded <= 0 || decoded > 32*1024*1024 || (long)offset+packed > tile.Length) return;
        byte[] bytes = Decode(tile, offset, packed, decoded);
        ReadScriptableIds(bytes);
        ReadElevatorHints(bytes, x, y);
        foreach (Match m in ResourcePath.Matches(Encoding.UTF8.GetString(bytes)))
            if (m.Value.EndsWith(".prefab", StringComparison.OrdinalIgnoreCase))
                PrefabHints.Add(new PrefabHint { Path = m.Value, X = x, Y = y });
    }
    public readonly HashSet<string> ShapeIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    public readonly HashSet<string> Paths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    public readonly HashSet<string> ScriptableIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

    private readonly List<byte[]> entitySections = new List<byte[]>();
    private readonly HashSet<Guid> textEntityIds = new HashSet<Guid>();

    private static readonly Regex ShapeId = new Regex(
        @"""shapeId""\s*:\s*""([0-9a-f-]{36})""", RegexOptions.IgnoreCase);
    private static readonly Regex ResourcePath = new Regex(
        @"\$(?:GAME|SURVIVAL|CONTENT)_DATA[/\\][^\x00-\x1f""<>|]*?\.(?:blueprint|prefab)",
        RegexOptions.IgnoreCase);
    private static readonly Regex EntityId = new Regex(
        @"""uuid""\s*:\s*""([0-9a-f-]{36})""", RegexOptions.IgnoreCase);
    // Node parameters are length-prefixed strings in compiled tiles/prefabs,
    // and descName/value records in editor JSON. Match UUID string values in
    // either representation; the catalog selector resolves only actual SOBs.
    private static readonly Regex ScriptableId = new Regex(
        @"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", RegexOptions.IgnoreCase);

    public readonly HashSet<string> NodeTags = new HashSet<string>(StringComparer.Ordinal);
    private static readonly Regex NodeTag = new Regex(@"[A-Z][A-Z_0-9]{2,64}");
    private void ReadScriptableIds(byte[] data)
    {
        string text = Encoding.UTF8.GetString(data);
        // ASCII preserves byte offsets for length-prefixed strings after binary data.
        foreach (Match tag in NodeTag.Matches(Encoding.ASCII.GetString(data))) {
            NodeTags.Add(tag.Value);
            NodeTags.Add(BoundedTag(data, tag, 3));
        }
        foreach (Match match in ScriptableId.Matches(text))
            ScriptableIds.Add(match.Value);
    }

    public void ReadResource(byte[] data)
    {
        ReadScriptableIds(data);
        if (data.Length >= 4 && Encoding.ASCII.GetString(data, 0, 4) == "FERP")
            entitySections.Add(data);
        string text = Encoding.UTF8.GetString(data);
        foreach (Match match in ShapeId.Matches(text))
        {
            Guid id;
            if (Guid.TryParse(match.Groups[1].Value, out id))
                ShapeIds.Add(id.ToString());
        }
        foreach (Match match in ResourcePath.Matches(text))
            Paths.Add(match.Value);
        foreach (Match match in EntityId.Matches(text))
        {
            Guid id;
            if (Guid.TryParse(match.Groups[1].Value, out id))
                textEntityIds.Add(id);
        }
    }

    public bool UsesEntity(string value)
    {
        Guid id;
        if (!Guid.TryParse(value, out id)) return false;
        if (textEntityIds.Contains(id)) return true;
        byte[] uuid = id.ToByteArray();
        Array.Reverse(uuid, 0, 4);
        Array.Reverse(uuid, 4, 2);
        Array.Reverse(uuid, 6, 2);
        foreach (byte[] section in entitySections)
        {
            int start = 0;
            int match;
            while ((match = Array.IndexOf(section, uuid[0], start)) >= 0 &&
                   match <= section.Length - uuid.Length)
            {
                int i = 1;
                while (i < uuid.Length && section[match + i] == uuid[i]) i++;
                if (i == uuid.Length) return true;
                start = match + 1;
            }
        }
        return false;
    }

    public void ReadTile(byte[] tile, int width, int height)
    {
        int header = BitConverter.ToInt32(tile, 40);
        int cellSize = BitConverter.ToInt32(tile, 44);
        int cells = checked(width * height);
        long headerEnd = header + (long)cells * cellSize;
        if (header < 60 || cellSize < 0xd4 || headerEnd > tile.Length)
            throw new InvalidDataException("The saved tile has an invalid cell table.");

        var sections = new HashSet<int>();
        for (int i = 0; i < cells; i++)
        {
            int cell = header + i * cellSize;
            ReadHintSection(tile, cell + 0xa4, headerEnd, i % width, i / width); // Nodes
            ReadHintSection(tile, cell + 0xc4, headerEnd, i % width, i / width); // Tagged prefabs
            ReadEntitySections(tile, cell + 0x54, headerEnd, sections);
            ReadSection(tile, cell + 0x94, headerEnd, sections); // Blueprints
            ReadSection(tile, cell + 0xc4, headerEnd, sections); // Prefabs
            if (cellSize >= 0x124)
                ReadEntitySections(tile, cell + 0xe4, headerEnd, sections); // Harvestables
            if (cellSize >= 0x164)
                ReadEntitySections(tile, cell + 0x124, headerEnd, sections); // Kinematics
        }
    }

    private void ReadEntitySections(byte[] tile, int descriptor, long headerEnd, HashSet<int> sections)
    {
        for (int lod = 0; lod < 4; lod++)
        {
            int slot = descriptor + lod * 4;
            if (BitConverter.ToInt32(tile, slot) == 0) continue;
            int offset = BitConverter.ToInt32(tile, slot + 0x10);
            int packed = BitConverter.ToInt32(tile, slot + 0x20);
            int decoded = BitConverter.ToInt32(tile, slot + 0x30);
            if (offset < headerEnd || packed <= 0 || decoded <= 0 || (long)offset + packed > tile.Length)
                throw new InvalidDataException("The tile has an invalid entity section.");
            if (sections.Add(offset))
                entitySections.Add(Decode(tile, offset, packed, decoded));
        }
    }

    private void ReadSection(byte[] tile, int descriptor, long headerEnd, HashSet<int> sections)
    {
        int count = BitConverter.ToInt32(tile, descriptor);
        if (count == 0) return;
        int offset = BitConverter.ToInt32(tile, descriptor + 4);
        int packed = BitConverter.ToInt32(tile, descriptor + 8);
        int decoded = BitConverter.ToInt32(tile, descriptor + 12);
        if (offset < headerEnd || packed <= 0 || decoded <= 0 ||
            (long)offset + packed > tile.Length)
            throw new InvalidDataException("The tile has an invalid creation or prefab section.");
        if (sections.Add(offset))
            ReadResource(Decode(tile, offset, packed, decoded));
    }

    private static int ReadLength(byte[] source, ref int position, int end, int length)
    {
        if (length == 15)
        {
            int extension;
            do
            {
                if (position >= end) throw InvalidSection();
                extension = source[position++];
                length = checked(length + extension);
            }
            while (extension == 255);
        }
        return length;
    }

    private static byte[] Decode(byte[] source, int pos, int packedSize, int decodedSize)
    {
        int end = pos + packedSize;
        var result = new byte[decodedSize];
        int written = 0;
        while (pos < end)
        {
            int token = source[pos++];
            int literals = ReadLength(source, ref pos, end, token >> 4);
            if (literals > end - pos || literals > result.Length - written) throw InvalidSection();
            Buffer.BlockCopy(source, pos, result, written, literals);
            pos += literals;
            written += literals;
            if (pos == end) break;

            if (end - pos < 2) throw InvalidSection();
            int distance = source[pos] + (source[pos + 1] << 8);
            pos += 2;
            int length = checked(ReadLength(source, ref pos, end, token & 15) + 4);
            if (distance == 0 || distance > written || length > result.Length - written)
                throw InvalidSection();

            for (int i = 0; i < length; i++)
            {
                result[written] = result[written - distance];
                written++;
            }
        }
        if (written != result.Length) throw InvalidSection();
        return result;
    }

    private static InvalidDataException InvalidSection()
    {
        return new InvalidDataException("The tile has a damaged creation or prefab section.");
    }
}
