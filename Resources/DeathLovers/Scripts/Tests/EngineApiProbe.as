//
// Created by Codex on 15.11.2026.
//

#include "../Runtime/NovelState.as"
#include "../Runtime/RuntimeValues.as"

class EngineApiProbe : ScriptBehaviour
{
    TextMesh@ display;
    TextMesh@ status;
    AudioSource@ audio;
    UISlider@ slider;
    UIToggle@ toggle;
    GameObject@ modal;
    uint clicks = 0;
    uint valueChanges = 0;
    uint toggleChanges = 0;
    uint rawAdvanceCount = 0;
    uint jsonChecks = 0;
    uint failures = 0;
    /// метки упавших проверок через запятую - видны в статусе пробы и в логе
    String failedChecks;
    bool narrow = false;
    bool printing = true;
    float elapsed = 0;
    bool monitorAudio = false;
    float audioStatusTimer = 0;

    void Start()
    {
        @display = cast<TextMesh@>(gameObject.GetOrCreateChild("Text").GetComponent("TextMesh"));
        @status = cast<TextMesh@>(gameObject.GetOrCreateChild("Status").GetComponent("TextMesh"));
        @audio = cast<AudioSource@>(gameObject.GetOrCreateChild("Audio").GetComponent("AudioSource"));
        @slider = cast<UISlider@>(gameObject.GetOrCreateChild("Volume").GetComponent("UISlider"));
        @toggle = cast<UIToggle@>(gameObject.GetOrCreateChild("Mute").GetComponent("UIToggle"));
        @modal = gameObject.GetOrCreateChild("Modal");
        modal.SetEnabled(false);
        if (!AudioMixer::Instance().HasGroup("Effects"))
        {
            AudioMixerGroup effects;
            effects.name = "Effects";
            effects.volume = 0.8f;
            AudioMixer::Instance().AddGroup(effects);
        }
        if (!AudioMixer::Instance().HasGroup("Interface"))
        {
            AudioMixerGroup interfaceAudio;
            interfaceAudio.name = "Interface";
            interfaceAudio.parent = "Effects";
            interfaceAudio.volume = 0.5f;
            AudioMixer::Instance().AddGroup(interfaceAudio);
        }
        audio.SetGroup("Interface");
        TestNativeApi();
        TestJson();
        SetFormattedText();
    }

    void Check(bool passed, const String &in name)
    {
        ++jsonChecks;
        if (passed)
        {
            return;
        }
        ++failures;
        failedChecks = failedChecks.empty() ? name : failedChecks + ", " + name;
        Debug::Instance().Error("EngineApiProbe : check failed: " + name);
    }

    void TestNativeApi()
    {
        Path folder("DeathLovers/Tests");
        Path file = folder.Concat("engine-api.json");
        Check(file.GetExtension() == "json", "path.GetExtension");
        Check(file.GetBaseName() == "engine-api", "path.GetBaseName");
        Check(file.GetBaseNameAndExt() == "engine-api.json", "path.GetBaseNameAndExt");
        Check(file.GetFolder().Concat("engine-api.json") == file, "path.GetFolder+Concat");
        Check(file.RemoveSubPath(folder) == Path("engine-api.json"), "path.RemoveSubPath");
        Check(file.ConcatExt("bak").GetExtension() == "bak", "path.ConcatExt");
        Check(folder < file || file < folder, "path.opCmp");

        String text = "Native";
        text += "Api";
        text.ToUpperInPlace();
        Check(text == "NATIVEAPI", "string.+=/ToUpperInPlace");
        text.ToLowerInPlace();
        Check(text == "nativeapi", "string.ToLowerInPlace");
        text.clear();
        Check(text.empty(), "string.clear");

        FVector3 a(1.0f, 2.0f, 3.0f);
        const FVector3 unitX = FVector3::UnitX();
        Check(a + unitX == FVector3(2.0f, 2.0f, 3.0f), "vector3.opAdd");
        Check((a - unitX) * 2.0f == FVector3(0.0f, 4.0f, 6.0f), "vector3.opSub/opMul");
        Check(-a == FVector3(-1.0f, -2.0f, -3.0f), "vector3.opNeg");
        Check(unitX.Cross(FVector3::UnitY()) == FVector3::UnitZ(), "vector3.Cross");
        Check(Math::Abs(unitX.Dot(FVector3::UnitY())) < 0.0001f, "vector3.Dot");
        Check(Math::Abs(FVector3(3.0f, 4.0f, 0.0f).Length() - 5.0f) < 0.0001f, "vector3.Length");
        FVector3 scaled = a;
        scaled *= 2.0f;
        scaled -= a;
        Check(scaled == a, "vector3.opMulAssign/opSubAssign");
        Check(Quaternion::Identity() * a == a, "quaternion.Identity*vector");
        Check(Math::Abs(FVector2(3.0f, 4.0f).Length() - 5.0f) < 0.0001f, "vector2.Length");
        Check(FColor::Red().r > 0.999f && FColor::Red().g < 0.001f, "color.Red");
        Check(Math::Abs(Math::Clamp(5.0f, 0.0f, 1.0f) - 1.0f) < 0.0001f, "math.Clamp");
        Check(Math::Abs(Math::Lerp(0.0f, 10.0f, 0.5f) - 5.0f) < 0.0001f, "math.Lerp");
        Check(Math::Abs(Math::Max(0.5f, 0.25f) - 0.5f) < 0.0001f, "math.Max");
        Check(Math::Abs(Math::Pow(2.0f, 0.5f) - 1.4142f) < 0.001f, "math.Pow");
        Check(Math::Abs(Math::LerpAngle(350.0f, 10.0f, 0.5f) - 360.0f) < 0.001f, "math.LerpAngle");
        Check(2.0f * a == a * 2.0f, "vector3.opMul_r");
        FVector3 listed = {1.0f, 2.0f, 3.0f};
        Check(listed == FVector3(1.0f, 2.0f, 3.0f), "vector3.list");
        FVector2 flat = {3, 4};
        Check(Math::Abs(flat.Length() - 5.0f) < 0.0001f, "vector2.list");

        TextMesh@ typedText;
        Check(gameObject.GetOrCreateChild("Text").GetComponent(@typedText), "component.GetComponent(@native)");
        Check(typedText is display, "component.sameNativeObject");
        CharacterController@ missingController;
        Check(!gameObject.GetComponent(@missingController) && missingController is null, "component.missing");
        EngineApiProbe@ probe;
        Check(gameObject.GetComponent(@probe) && probe.failures == failures, "component.GetComponent(@scriptClass)");
        IBehaviour@ behaviour;
        Check(gameObject.GetComponent(@behaviour), "component.GetComponent(@IBehaviour)");

        Check("  padded \t".Trim() == "padded", "string.Trim");
        Check("a,,b".Split(",").size() == 3 && "a,,b".Split(",")[1] == "", "string.Split");
        Check(" one  two ".SplitWords().size() == 2, "string.SplitWords");
        Check(String::Join("a,,b".Split(","), "+") == "a++b", "string.Join");
        Check("x-y-z".Replace("-", "") == "xyz", "string.Replace");
        Check("MiXeD".ToLower() == "mixed" && "MiXeD".ToUpper() == "MIXED", "string.ToLower/ToUpper");
        Check("42".ToInt() == 42 && "4.5".ToInt(-1) == -1, "string.ToInt");
        Check("4.5".IsNumber() && !" 4".IsNumber(), "string.IsNumber");
        Check(Math::Abs("-1.25e2".ToFloat() + 125.0f) < 0.001f && Math::Abs("invalid".ToFloat()) < 0.000001f, "string.ToFloat");
        Check("item " + 7 == "item 7", "string.opAdd(int)");
        Check(7 + " items" == "7 items", "string.opAdd_r(int)");
        Check(String::FromFloat(1.5, 2) == "1.50", "string.FromFloat");
        Check(String::ToHex(255, 4) == "00ff" && String::ToHex(0xaf63dc4c8601ec8c) == "af63dc4c8601ec8c", "string.ToHex");
        Check("".Fnv1a64() == 0xcbf29ce484222325 && "a".Fnv1a64() == 0xaf63dc4c8601ec8c, "string.Fnv1a64");
        Vector<uint> graphemes = "aёb".GraphemeStarts();
        Check(graphemes.size() == 3 && graphemes[1] == 1 && graphemes[2] == 3, "string.GraphemeStarts");
        Check("abc".find("c") == 2 && "abc".find("z") == -1, "string.find");
        Check("abc".starts_with("ab") && "abc".ends_with(""), "string.starts_with/ends_with");
        Check(Path("a/b") + ".bak" == Path("a/b.bak"), "path.opAdd(String)");
    }

    void TestJson()
    {
        JsonValue document;
        Check(document.LoadResource("DeathLovers/Tests/engine-api.json"), "json.LoadResource");
        Check(document.View().Get("schemaVersion").GetInt() == 1, "json.schemaVersion");
        JsonValueView@ fixture = document.View().Get("state");
        Check(fixture.Get("score").GetInt() == 7, "json.GetInt");
        Check(fixture.Get("enabled").GetBool(), "json.GetBool");
        double fraction = fixture.Get("fraction").GetNumber();
        Check(fraction > 0.249999 && fraction < 0.250001, "json.GetNumber");
        Check(fixture.Get("empty").GetKind() == JsonValueKind::Null, "json.nullKind");
        Check(fixture.Get("empty").IsValid(), "json.nullIsValid");
        JsonValueView@ items = fixture.Get("items");
        Check(items.GetCount() == 3, "json.GetCount");
        Check(items.At(0).GetInt() == 1, "json.At");
        Check(items.At(2).Get("nested").At(0).GetBool(), "json.nested[0]");
        Check(!items.At(2).Get("nested").At(1).GetBool(), "json.nested[1]");
        JsonValueView missing;
        Check(!missing.IsValid(), "json.defaultViewInvalid");
        JsonValue@ independent = fixture.Clone();
        JsonValue replacement;
        replacement.SetInt(99);
        Check(independent.Set("score", replacement), "json.Set");
        Check(independent.View().Get("score").GetInt() == 99, "json.cloneChanged");
        Check(fixture.Get("score").GetInt() == 7, "json.originalUnchanged");

        NovelState source;
        source.core.schemaVersion = 2;
        String title = "Кириллица";
        source.core.position = title;
        source.core.frames.resize(1);
        source.core.frames[0].label = "return";
        source.core.frames[0].picks.pushBack(2);
        source.core.vars.roots = 7;
        source.core.vars.canteen_visited = true;
        source.core.frames[0].afterCall.pushBack(source.core.vars);
        NovelHistoryEntry entry;
        entry.lineId = "probe";
        entry.text = "Original";
        source.core.history.pushBack(entry);
        NovelCharacter character;
        character.resourceId = "original";
        source.core.presentation.characters.set("ch_p", character);
        source.rollbackCheckpoints.pushBack(source.core);

        NovelState copy;
        copy = source;
        copy.core.vars.roots = 99;
        copy.core.frames[0].afterCall[0].roots = 99;
        copy.core.history[0].text = "Changed";
        copy.core.presentation.characters.at("ch_p").resourceId = "changed";
        copy.core.frames[0].label = "changed";
        Check(source.core.vars.roots == 7 && source.core.frames[0].afterCall[0].roots == 7, "copy.varsIndependent");
        Check(source.core.history[0].text == "Original", "copy.historyIndependent");
        Check(source.core.presentation.characters.at("ch_p").resourceId == "original", "copy.mapIndependent");
        Check(source.core.frames[0].label == "return", "copy.framesIndependent");
        Check(copy.rollbackCheckpoints[0].history[0].text == "Original", "copy.checkpointsCopied");

        String encoded = SerializeScriptValue(source);
        NovelState restored;
        Check(DeserializeScriptValue(encoded, restored), "snapshot.Deserialize");
        Check(restored.core.vars.roots == 7 && restored.core.vars.canteen_visited, "snapshot.vars");
        Check(restored.core.position == title, "snapshot.utf8String");
        Check(restored.core.frames.size() == 1 && restored.core.frames[0].picks.size() == 1 && restored.core.frames[0].picks[0] == 2, "snapshot.frames");
        Check(restored.core.history.size() == 1 && restored.core.history[0].text == "Original", "snapshot.history");
        Check(restored.core.presentation.characters.at("ch_p").resourceId == "original", "snapshot.map");
        Check(restored.rollbackCheckpoints.size() == 1 && restored.rollbackCheckpoints[0].frames[0].label == "return", "snapshot.checkpoints");
        restored.core.history[0].text = "Changed";
        Check(DeserializeScriptValue(encoded, restored), "snapshot.DeserializeOverExisting");
        Check(restored.core.history[0].text == "Original", "snapshot.overwritesHistory");
        Check(restored.rollbackCheckpoints[0].history[0].text == "Original", "snapshot.overwritesCheckpoints");
        Check(!DeserializeScriptValue("{broken", restored), "snapshot.rejectsBroken");
        NovelState empty;
        Check(DeserializeScriptValue(SerializeScriptValue(empty), restored), "snapshot.DeserializeEmpty");
        Check(restored.core.frames.size() == 0 && restored.core.vars.roots == 0 && restored.core.history.size() == 0 &&
            restored.rollbackCheckpoints.size() == 0 && restored.core.presentation.characters.size() == 0, "snapshot.emptyClears");
        status.SetText(failures == 0 ? "Native API, typed snapshots and external JSON: passed in this run" :
            "FAIL " + failures + "/" + jsonChecks + ": " + failedChecks);
    }

    void SetFormattedText()
    {
        display.SetText("Кириллица: ё, й; ё = один символ.\nПеренос по ширине; жирный, курсив, подчёркивание и зачёркивание. Диапазоны перекрываются.");
        TextStyle first;
        first.begin = 0;
        first.end = 30;
        first.bold = true;
        first.relativeSize = 1.2f;
        display.AddStyle(first);
        TextStyle second;
        second.begin = 15;
        second.end = 55;
        second.italic = true;
        second.underline = true;
        second.color.x = 0.5f;
        display.AddStyle(second);
        TextStyle third;
        third.begin = 40;
        third.end = 75;
        third.strike = true;
        third.color.w = 0.6f;
        display.AddStyle(third);
        elapsed = 0;
        printing = true;
        display.SetVisibleGraphemeCount(0);
    }

    void Update(float dt)
    {
        if (monitorAudio)
        {
            audioStatusTimer += dt;
            if (audioStatusTimer >= 1.0f)
            {
                audioStatusTimer = 0;
                //String state = audio.IsPaused() ? "paused" : audio.IsPlaying() ? "playing" : "stopped";
                //status.SetText("AUDIO: " + state + "; position=" + audio.GetPlaybackPosition()
                //    + "; source=" + audio.GetVolume() + "; master=" + AudioMixer::Instance().GetMasterVolume()
                //    + "; group=" + AudioMixer::Instance().GetGain("Interface")
                //    + (AudioMixer::Instance().IsMuted() ? "; MUTED" : "; unmuted"));
            }
        }
        elapsed += dt;
        if (printing)
        {
            uint count = uint(elapsed * 20.0f);
            display.SetVisibleGraphemeCount(count);
            if (count >= display.GetGraphemeCount())
            {
                printing = false;
            }
        }
        display.SetCharacterEffect(elapsed, 1.0f, 0.4f, 8.0f);
        if (!gameObject.GetScene().IsUIInputConsumed() && Input::Instance().GetKeyDown(KeyCode::Space))
        {
            ++rawAdvanceCount;
        }
    }

    void OnClick()
    {
        ++clicks;
        status.SetText("CLICK: check clicks in Inspector; one release = one click");
    }

    void OpenModal()
    {
        modal.SetEnabled(true);
    }

    void CloseModal()
    {
        modal.SetEnabled(false);
    }

    void OnSlider()
    {
        ++valueChanges;
        audio.SetVolume(slider.GetValue());
        status.SetText("SLIDER: pointer capture and arrows; source volume changed");
    }

    void OnToggle()
    {
        ++toggleChanges;
        AudioMixer::Instance().SetMuted(toggle.GetValue());
        TextMesh@ label = cast<TextMesh@>(gameObject.GetOrCreateChild("Mute").GetOrCreateChild("MuteLabel").GetComponent("TextMesh"));
        label.SetText(toggle.GetValue() ? "[X] Master mute: ON" : "[ ] Master mute: OFF");
        status.SetText("TOGGLE: master mute changed");
    }

    void ResizeText()
    {
        narrow = !narrow;
        TransformRect@ rect = cast<TransformRect@>(gameObject.GetOrCreateChild("Text").GetTransform());
        FVector2 size;
        size.x = narrow ? 420.0f : 850.0f;
        size.y = rect.GetSizeDelta().y;
        rect.SetSize(size);
        SetFormattedText();
    }

    void PlainText()
    {
        display.SetText("Новая реплика: прежние стили не должны сохраняться.\n\nПосле пустой строки.");
        printing = false;
    }

    void PrepareAudioTest()
    {
        audio.Stop();
        toggle.SetValue(false);
        slider.SetValue(0.75f);
        AudioMixer::Instance().SetMuted(false);
        AudioMixer::Instance().SetMasterVolume(1.0f);
        AudioMixer::Instance().SetGroupVolume("Effects", 1.0f);
        AudioMixer::Instance().SetGroupVolume("Interface", 1.0f);
        AudioMixer::Instance().SetGroupMuted("Effects", false);
        AudioMixer::Instance().SetGroupMuted("Interface", false);
        audio.SetVolume(0.75f);
        monitorAudio = false;
        audioStatusTimer = 0;
    }

    void PlayWav()
    {
        PrepareAudioTest();
        audio.SetSpatialize(SpatializeMode::Off);
        audio.SetPath("DeathLovers/Audio/Tests/Door.wav");
        audio.SetLoop(true);
        monitorAudio = audio.Play();
        status.SetText(monitorAudio ? "WAV: mix reset; starting playback" : "WAV: Play failed; see log");
    }

    void PlayOgg()
    {
        PrepareAudioTest();
        audio.SetSpatialize(SpatializeMode::Off);
        audio.SetPath("DeathLovers/Audio/Tests/main_menu.ogg");
        audio.SetLoop(true);
        monitorAudio = audio.Play();
        status.SetText(monitorAudio ? "OGG: mix reset; starting playback" : "OGG: Play failed; see log");
    }

    void PauseAudio()
    {
        audio.Pause();
    }

    void ResumeAudio()
    {
        audio.Resume();
    }

    void SeekAudio()
    {
        status.SetText(audio.Seek(1.0f) ? "SEEK: moved to one second" : "SEEK: failed; start playback first");
    }

    void StopAudio()
    {
        monitorAudio = false;
        audio.Stop();
        status.SetText("AUDIO: stopped");
    }

    void MixAudio()
    {
        audio.SetVolume(0.75f);
        AudioMixer::Instance().SetMasterVolume(0.5f);
        AudioMixer::Instance().SetGroupVolume("Effects", 0.8f);
        AudioMixer::Instance().SetGroupVolume("Interface", 0.5f);
        Check(audio.GetVolume() >= 0.749999f && audio.GetVolume() <= 0.750001f, "mix.sourceVolume");
        status.SetText("MIX: source=0.75; master=0.5; Effects=0.8; Interface=0.5; effective=0.15");
    }

    void DestroyReceiver()
    {
        gameObject.GetOrCreateChild("Receiver").Destroy();
        status.SetText("Target destroyed: Test Target must report unavailable target");
    }

    int WrongSignature()
    {
        return 1;
    }
}

class EngineApiReceiver : ScriptBehaviour
{
    uint received = 0;

    void Receive()
    {
        ++received;
    }
}
