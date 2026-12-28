using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;

namespace McAaCompanion.Parsers;

public enum NbtTagType : byte
{
    End = 0,
    Byte = 1,
    Short = 2,
    Int = 3,
    Long = 4,
    Float = 5,
    Double = 6,
    ByteArray = 7,
    String = 8,
    List = 9,
    Compound = 10,
    IntArray = 11,
    LongArray = 12
}

public sealed class NbtCompound
{
    private readonly Dictionary<string, object?> _tags = new(StringComparer.Ordinal);

    public IReadOnlyDictionary<string, object?> Tags => _tags;

    public object? this[string key]
    {
        get => _tags.TryGetValue(key, out var v) ? v : null;
        set => _tags[key] = value;
    }

    public bool TryGetCompound(string key, out NbtCompound compound)
    {
        if (_tags.TryGetValue(key, out var val) && val is NbtCompound c)
        {
            compound = c;
            return true;
        }
        compound = null!;
        return false;
    }

    public bool TryGetList(string key, out List<object?> list)
    {
        if (_tags.TryGetValue(key, out var val) && val is List<object?> l)
        {
            list = l;
            return true;
        }
        list = null!;
        return false;
    }

    public string? GetString(string key) =>
        _tags.TryGetValue(key, out var val) ? val as string : null;

    public int? GetIntLike(string key)
    {
        if (!_tags.TryGetValue(key, out var val) || val is null) return null;
        return val switch
        {
            sbyte b => b,
            byte ub => ub,
            short s => s,
            int i => i,
            long l => (int)l,
            _ => null
        };
    }

    public float? GetFloatLike(string key)
    {
        if (!_tags.TryGetValue(key, out var val) || val is null) return null;
        return val switch
        {
            float f => f,
            double d => (float)d,
            int i => i,
            short s => s,
            sbyte b => b,
            _ => null
        };
    }
}

/// <summary>
/// Complete zero-dependency Minecraft Java binary NBT reader (supports GZIP & uncompressed, all 13 tag types).
/// </summary>
public static class NbtReader
{
    private const int MaxDepth = 64;

    public static NbtCompound ParseFile(string path)
    {
        using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        return ParseStream(fs);
    }

    public static NbtCompound ParseBytes(byte[] bytes)
    {
        using var ms = new MemoryStream(bytes, writable: false);
        return ParseStream(ms);
    }

    public static NbtCompound ParseStream(Stream input)
    {
        using var buffered = new MemoryStream();
        input.CopyTo(buffered);
        var raw = buffered.ToArray();

        if (raw.Length >= 2 && raw[0] == 0x1F && raw[1] == 0x8B)
        {
            using var compressed = new MemoryStream(raw, writable: false);
            using var gzip = new GZipStream(compressed, CompressionMode.Decompress);
            using var decompressed = new MemoryStream();
            gzip.CopyTo(decompressed);
            raw = decompressed.ToArray();
        }

        var cursor = new ByteCursor(raw);
        var rootType = (NbtTagType)cursor.ReadByte();
        if (rootType != NbtTagType.Compound)
        {
            throw new InvalidDataException($"Expected root NBT Compound (10), got {(byte)rootType}.");
        }

        _ = cursor.ReadString(); // root name (typically empty)
        return ReadCompound(ref cursor, 0);
    }

    private static NbtCompound ReadCompound(ref ByteCursor cursor, int depth)
    {
        if (depth > MaxDepth)
        {
            throw new InvalidDataException("NBT nesting depth exceeded safety limit.");
        }

        var compound = new NbtCompound();
        while (cursor.Remaining > 0)
        {
            var tagType = (NbtTagType)cursor.ReadByte();
            if (tagType == NbtTagType.End)
            {
                break;
            }

            var name = cursor.ReadString();
            compound[name] = ReadPayload(ref cursor, tagType, depth + 1);
        }

        return compound;
    }

    private static object? ReadPayload(ref ByteCursor cursor, NbtTagType type, int depth)
    {
        switch (type)
        {
            case NbtTagType.Byte:
                return unchecked((sbyte)cursor.ReadByte());
            case NbtTagType.Short:
                return cursor.ReadInt16BigEndian();
            case NbtTagType.Int:
                return cursor.ReadInt32BigEndian();
            case NbtTagType.Long:
                return cursor.ReadInt64BigEndian();
            case NbtTagType.Float:
                return cursor.ReadSingleBigEndian();
            case NbtTagType.Double:
                return cursor.ReadDoubleBigEndian();
            case NbtTagType.ByteArray:
            {
                var len = cursor.ReadInt32BigEndian();
                ValidateLength(len, cursor.Remaining, 1);
                return cursor.ReadBytes(len);
            }
            case NbtTagType.String:
                return cursor.ReadString();
            case NbtTagType.List:
            {
                var elementType = (NbtTagType)cursor.ReadByte();
                var count = cursor.ReadInt32BigEndian();
                if (count <= 0) return new List<object?>();
                if (depth > MaxDepth) throw new InvalidDataException("NBT list depth exceeded.");
                ValidateLength(count, cursor.Remaining, elementType == NbtTagType.End ? 0 : 1);
                var list = new List<object?>(Math.Min(count, 4096));
                for (var i = 0; i < count; i++)
                {
                    list.Add(ReadPayload(ref cursor, elementType, depth + 1));
                }
                return list;
            }
            case NbtTagType.Compound:
                return ReadCompound(ref cursor, depth);
            case NbtTagType.IntArray:
            {
                var len = cursor.ReadInt32BigEndian();
                ValidateLength(len, cursor.Remaining, 4);
                var arr = new int[len];
                for (var i = 0; i < len; i++) arr[i] = cursor.ReadInt32BigEndian();
                return arr;
            }
            case NbtTagType.LongArray:
            {
                var len = cursor.ReadInt32BigEndian();
                ValidateLength(len, cursor.Remaining, 8);
                var arr = new long[len];
                for (var i = 0; i < len; i++) arr[i] = cursor.ReadInt64BigEndian();
                return arr;
            }
            default:
                throw new InvalidDataException($"Unknown NBT tag type: {(byte)type}");
        }
    }

    private static void ValidateLength(int count, int remaining, int minBytesPerElement)
    {
        if (count < 0 || (long)count * minBytesPerElement > remaining)
        {
            throw new InvalidDataException($"Invalid NBT array/list length {count} with {remaining} bytes remaining.");
        }
    }

    private struct ByteCursor
    {
        private readonly byte[] _data;
        private int _pos;

        public ByteCursor(byte[] data)
        {
            _data = data;
            _pos = 0;
        }

        public int Remaining => _data.Length - _pos;

        public byte ReadByte()
        {
            Ensure(1);
            return _data[_pos++];
        }

        public short ReadInt16BigEndian()
        {
            Ensure(2);
            var val = BinaryPrimitives.ReadInt16BigEndian(_data.AsSpan(_pos, 2));
            _pos += 2;
            return val;
        }

        public ushort ReadUInt16BigEndian()
        {
            Ensure(2);
            var val = BinaryPrimitives.ReadUInt16BigEndian(_data.AsSpan(_pos, 2));
            _pos += 2;
            return val;
        }

        public int ReadInt32BigEndian()
        {
            Ensure(4);
            var val = BinaryPrimitives.ReadInt32BigEndian(_data.AsSpan(_pos, 4));
            _pos += 4;
            return val;
        }

        public long ReadInt64BigEndian()
        {
            Ensure(8);
            var val = BinaryPrimitives.ReadInt64BigEndian(_data.AsSpan(_pos, 8));
            _pos += 8;
            return val;
        }

        public float ReadSingleBigEndian()
        {
            Ensure(4);
            var val = BinaryPrimitives.ReadSingleBigEndian(_data.AsSpan(_pos, 4));
            _pos += 4;
            return val;
        }

        public double ReadDoubleBigEndian()
        {
            Ensure(8);
            var val = BinaryPrimitives.ReadDoubleBigEndian(_data.AsSpan(_pos, 8));
            _pos += 8;
            return val;
        }

        public byte[] ReadBytes(int count)
        {
            Ensure(count);
            var result = new byte[count];
            Buffer.BlockCopy(_data, _pos, result, 0, count);
            _pos += count;
            return result;
        }

        public string ReadString()
        {
            var len = ReadUInt16BigEndian();
            Ensure(len);
            var str = Encoding.UTF8.GetString(_data, _pos, len);
            _pos += len;
            return str;
        }

        private void Ensure(int needed)
        {
            if (_pos + needed > _data.Length)
            {
                throw new EndOfStreamException($"Unexpected end of NBT stream (needed {needed}, remaining {Remaining}).");
            }
        }
    }
}
