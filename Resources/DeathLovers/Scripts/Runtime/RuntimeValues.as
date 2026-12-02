//
// Created by Codex on 17.11.2026.
//

namespace RuntimeValues
{
    bool Space(uint ch)
    {
        return ch == 32 || ch == 9 || ch == 10 || ch == 13;
    }

    bool Digit(uint ch)
    {
        return ch >= 48 && ch <= 57;
    }

    /// Позиция байта ch начиная с begin; длина строки, если байта нет
    uint Find(const String &in text, uint ch, uint begin)
    {
        for (uint i = begin; i < text.length(); ++i)
        {
            if (text.byteAt(i) == ch)
            {
                return i;
            }
        }
        return text.length();
    }

    String Text(JsonValueView@ value, const String &in key)
    {
        return value.Has(key) && value.Get(key).GetKind() == JsonValueKind::String ? value.Get(key).GetString() : "";
    }

    Value@ FromJson(JsonValueView@ source)
    {
        Value result;
        if (source.GetKind() == JsonValueKind::String)
        {
            String text = source.GetString();
            result.set(text);
        }
        else if (source.GetKind() == JsonValueKind::Integer)
        {
            int64 integer = source.GetInt();
            result.set(integer);
        }
        else if (source.GetKind() == JsonValueKind::Boolean)
        {
            bool boolean = source.GetBool();
            result.set(boolean);
        }
        else if (source.GetKind() == JsonValueKind::Number)
        {
            double number = source.GetNumber();
            result.set(number);
        }
        return result;
    }

    bool SameType(Value@ left, Value@ right)
    {
        bool boolean;
        int64 integer;
        double number;
        String text;
        return (left.get(boolean) && right.get(boolean)) ||
            (left.get(integer) && right.get(integer)) || (left.get(number) && right.get(number)) ||
            (left.get(text) && right.get(text));
    }

    bool Equal(Value@ left, Value@ right)
    {
        bool aBool, bBool;
        int64 aInt, bInt;
        double aNumber, bNumber;
        String aText, bText;
        if (left.get(aBool) && right.get(bBool))
        {
            return aBool == bBool;
        }
        if (left.get(aInt) && right.get(bInt))
        {
            return aInt == bInt;
        }
        if (left.get(aNumber) && right.get(bNumber))
        {
            double difference = aNumber - bNumber;
            return difference > -0.000001 && difference < 0.000001;
        }
        return left.get(aText) && right.get(bText) && aText == bText;
    }
}
