using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

public sealed class AssetTileReferences
{
    public readonly HashSet<string> ShapeIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    public readonly HashSet<string> Paths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

    private readonly List<byte[]> entitySections = new List<byte[]>();
    private readonly HashSet<Guid> textEntityIds = new HashSet<Guid>();

    private static readonly Regex ShapeId = new Regex(
        @"""shapeId""\s*:\s*""([0-9a-f-]{36})""", RegexOptions.IgnoreCase);
    private static readonly Regex ResourcePath = new Regex(
        @"\$(?:GAME|SURVIVAL|CONTENT)_DATA[/\\][^\x00-\x1f""<>|]*?\.(?:blueprint|prefab)",
        RegexOptions.IgnoreCase);
    private static readonly Regex EntityId = new Regex(
        @"""uuid""\s*:\s*""([0-9a-f-]{36})""", RegexOptions.IgnoreCase);

    public void ReadResource(byte[] data)
    {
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
