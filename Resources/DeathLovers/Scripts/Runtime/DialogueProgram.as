//
// Created by Codex on 17.11.2026.
//

#include "RuntimeValues.as"
#include "NovelState.as"

class DialogueProgram
{
    String plain;
    Vector<DialogueToken> tokens;
    Vector<DialogueSpan> spans;
    uint tokenCount = 0;
    uint spanCount = 0;
    /// токены первого прохода Compile с байтовыми позициями; переиспользуется между репликами
    Vector<DialogueToken> pending;
    uint pendingCount = 0;
    String diagnostic;
    bool noWait = false;

    bool Punctuation(uint ch)
    {
        return ch == 46 || ch == 44 || ch == 59 || ch == 58 || ch == 33 || ch == 63;
    }

    String AutoWaits(const String &in source)
    {
        String text = source.Replace("…", "...");
        uint length = text.length();
        // текст копируется в результат кусками между вставками, а не по байту
        String result;
        uint copied = 0;
        bool inside = false;
        for (uint i = 0; i < length; ++i)
        {
            uint ch = text.byteAt(i);
            if (ch == 123)
            {
                inside = true;
            }
            if (ch == 125)
            {
                inside = false;
            }
            if (inside || !Punctuation(ch))
            {
                continue;
            }
            if (ch == 46 && i > 0 && i + 1 < length && RuntimeValues::Digit(text.byteAt(i - 1)) && RuntimeValues::Digit(text.byteAt(i + 1)))
            {
                continue;
            }
            uint j = i + 1;
            bool hasWait = false;
            while (j < length)
            {
                if (RuntimeValues::Space(text.byteAt(j)))
                {
                    ++j;
                    continue;
                }
                if (text.byteAt(j) == 123)
                {
                    uint close = RuntimeValues::Find(text, 125, j);
                    if (close == length)
                    {
                        break;
                    }
                    String tag = text.substring(j + 1, close - j - 1).Trim();
                    if (tag == "w" || tag.starts_with("w="))
                    {
                        hasWait = true;
                        break;
                    }
                    j = close + 1;
                    continue;
                }
                break;
            }
            bool group = (i > 0 && Punctuation(text.byteAt(i - 1))) || (i + 1 < length && Punctuation(text.byteAt(i + 1)));
            if (!hasWait && (group || j < length))
            {
                result += text.substring(copied, i + 1 - copied);
                result += "{w=0.25}";
                copied = i + 1;
            }
        }
        result += text.substring(copied);
        return result;
    }

    float Parameter(const String &in tag, const String &in key, float fallback)
    {
        for (uint i = 0; i + key.length() <= tag.length(); ++i)
        {
            if (tag.substring(i, key.length()) == key)
            {
                uint begin = i + key.length();
                uint end = RuntimeValues::Find(tag, 58, begin);
                return tag.substring(begin, end - begin).ToFloat();
            }
        }
        return fallback;
    }

    void Token(const String &in kind, uint index, float value, float cps)
    {
        if (tokenCount >= tokens.size())
        {
            tokens.resize(tokenCount + 1);
        }
        DialogueToken@ token = tokens[tokenCount++];
        token.kind = kind;
        token.index = index;
        token.value = value;
        token.cps = cps;
    }

    void PendingToken(const String &in kind, uint position, float value, float cps)
    {
        if (pendingCount >= pending.size())
        {
            pending.resize(pendingCount + 1);
        }
        DialogueToken@ token = pending[pendingCount++];
        token.kind = kind;
        token.index = position;
        token.value = value;
        token.cps = cps;
    }

    /// Число графем plain до байтовой позиции: начала графем строки и ее префикса до этой позиции совпадают
    uint Visible(const Vector<uint> &in starts, uint position)
    {
        uint low = 0;
        uint high = starts.size();
        while (low < high)
        {
            uint middle = (low + high) / 2;
            if (starts[middle] < position)
            {
                low = middle + 1;
            }
            else
            {
                high = middle;
            }
        }
        return low;
    }

    /// Второй проход Compile: байтовые позиции -> номера графем, кусок текста "run" -> токен на каждую графему
    void Resolve()
    {
        Vector<uint> starts = plain.GraphemeStarts();
        uint startCount = starts.size();
        uint consumed = 0;
        for (uint t = 0; t < pendingCount; ++t)
        {
            DialogueToken@ token = pending[t];
            while (consumed < startCount && starts[consumed] < token.index)
            {
                ++consumed;
            }
            if (token.kind != "run")
            {
                Token(token.kind, consumed, token.value, token.cps);
                continue;
            }
            uint end = token.index + uint(token.value);
            for (; consumed < startCount && starts[consumed] < end; ++consumed)
            {
                Token(RuntimeValues::Space(plain.byteAt(starts[consumed])) ? "space" : "glyph", consumed + 1, 0, token.cps);
            }
        }
        for (uint j = 0; j < spanCount; ++j)
        {
            DialogueSpan@ span = spans[j];
            span.begin = Visible(starts, span.begin);
            span.end = Visible(starts, span.end);
        }
    }

    void Compile(const String &in source, bool autoWait)
    {
        plain = "";
        diagnostic = "";
        noWait = false;
        tokenCount = 0;
        pendingCount = 0;
        spanCount = 0;
        tokens.reserve(source.length());
        spans.reserve(16);
        String text = autoWait ? AutoWaits(source) : source;
        uint length = text.length();
        // Первый проход: текст между тегами копируется в plain целиком, позиции токенов и спанов - байты plain.
        // Номера графем считает Resolve одним проходом, а не пересчетом plain на каждый символ.
        bool tagsClosed = true;
        float cps = 1;
        for (uint i = 0; i < length;)
        {
            if (text.byteAt(i) == 123)
            {
                uint close = RuntimeValues::Find(text, 125, i);
                if (close == length)
                {
                    diagnostic = "Unclosed text tag";
                    tagsClosed = false;
                    break;
                }
                uint position = plain.length();
                String tag = text.substring(i + 1, close - i - 1);
                uint equal = RuntimeValues::Find(tag, 61, 0);
                String name = tag.substring(0, equal);
                if (tag == "w")
                {
                    PendingToken("input", position, 0, cps);
                }
                else if (tag.starts_with("w="))
                {
                    PendingToken("pause", position, tag.substring(2, tag.length() - 2).ToFloat(), cps);
                }
                else if (tag == "nw")
                {
                    noWait = true;
                }
                else if (tag.starts_with("/"))
                {
                    String closing = tag.substring(1, tag.length() - 1);
                    bool found = false;
                    for (int j = int(spanCount) - 1; j >= 0; --j)
                    {
                        DialogueSpan@ span = spans[uint(j)];
                        if (!span.closed && span.name == closing)
                        {
                            span.end = position;
                            span.closed = true;

                            found = true;
                            break;
                        }
                    }
                    if (!found)
                    {
                        diagnostic = diagnostic + " Ignored extra closing tag: " + tag;
                    }
                }
                else
                {
                    if (name != "b" && name != "i" && name != "u" && name != "s" && name != "size" && name != "alpha" && name != "cps" && name != "shader")
                    {
                        diagnostic = diagnostic + " Unsupported tag: " + tag;
                    }
                    if (spanCount >= spans.size())
                    {
                        spans.resize(spanCount + 1);
                    }
                    DialogueSpan@ span = spans[spanCount];
                    span.name = name;
                    span.tag = tag;
                    span.begin = position;
                    span.end = 0;
                    span.closed = false;
                    float currentSize = 33;
                    for (uint j = 0; j < spanCount; ++j)
                    {
                        DialogueSpan@ open = spans[j];
                        if (!open.closed && open.name == "size")
                        {
                            String sizeTag = open.tag;
                            currentSize += sizeTag.substring(5, sizeTag.length() - 5).ToFloat();
                        }
                    }
                    float delta = name == "size" ? tag.substring(5, tag.length() - 5).ToFloat() : 0;
                    span.relativeSize = currentSize > 0 ? (currentSize + delta) / currentSize : 1;
                    ++spanCount;
                }
                cps = 1;
                for (uint j = 0; j < spanCount; ++j)
                {
                    DialogueSpan@ span = spans[j];
                    if (span.name == "cps" && !span.closed)
                    {
                        String value = span.tag;
                        if (value.starts_with("cps=*"))
                        {
                            cps *= value.substring(5, value.length() - 5).ToFloat();
                        }
                    }
                }
                i = close + 1;
                continue;
            }
            uint next = RuntimeValues::Find(text, 123, i);
            PendingToken("run", plain.length(), float(next - i), cps);
            plain += text.substring(i, next - i);
            i = next;
        }
        Resolve();
        if (!tagsClosed)
        {
            return;
        }
        uint visible = plain.graphemeCount();
        for (uint j = 0; j < spanCount; ++j)
        {
            DialogueSpan@ span = spans[j];
            if (!span.closed)
            {
                span.end = visible;
            }
        }
    }

    void Paint(TextMesh@ target)
    {
        target.SetText(plain);
        for (uint i = 0; i < spanCount; ++i)
        {
            DialogueSpan@ span = spans[i];
            String name = span.name;
            String tag = span.tag;
            TextStyle style;
            style.begin = uint(span.begin);
            style.end = uint(span.end);
            if (style.begin >= style.end || name == "cps")
            {
                continue;
            }
            style.bold = name == "b";
            style.italic = name == "i";
            style.underline = name == "u";
            style.strike = name == "s";
            if (name == "size")
            {
                style.relativeSize = float(span.relativeSize);
            }
            if (tag.starts_with("alpha=*"))
            {
                style.color.w = tag.substring(7, tag.length() - 7).ToFloat();
            }
            if (tag.starts_with("shader=wave"))
            {
                style.customData0.x = Parameter(tag, "u__amplitude=", 5);
                style.customData0.y = Parameter(tag, "u__frequency=", 2);
                style.customData0.z = Parameter(tag, "u__wavelength=", 20);
            }
            if (tag.starts_with("shader=shake"))
            {
                style.customData1.x = Parameter(tag, "u__amplitude=", 1.5f);
                style.customData1.y = Parameter(tag, "u__speed=", 50);
            }
            target.AddStyle(style);
        }
    }
}
