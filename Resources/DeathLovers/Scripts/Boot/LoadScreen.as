//
// Created by Monika on 22.11.2026.
//

class GameGlobalData {
    Vector<ResourceRef<Texture>> textures;
    /// музыка декодируется асинхронно; ссылки держат ее загруженной, чтобы смена трека не ждала диска
    Vector<ResourceRef<Sound>> music;
    ResourceRef<FontAsset> mainFont;
}
GameGlobalData gGameGlobalData;

class LoadingScreen : ScriptBehaviour
{
    EntityRef<TextMesh> statusText;
    EntityRef<TextMesh> preloadText;
    EntityRef<TextMesh> preloadTextSystem;

    private Vector<Path> gameResources;
    private uint totalResources = 0;
    private uint totalGraphemes = 0;
    private String tempText;
    private String preloadChars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789!@#$%^&*()-_=+[]{}|;:'\",.<>/?`~\\ ";
    private bool isSystemTextLoaded = false;
    private bool isTextLoaded = false;
    private bool isTextQueued = false;
    private bool isTexturesQueued = false;

    void Update(float dt)
    {
        Application@ application = ApplicationManager::Instance().GetApplication();
        if (!statusText.hasValue()) {
            return;
        }
        TextMesh@ statusTextMesh = statusText.get();

        if (!isSystemTextLoaded && preloadTextSystem.hasValue()) {
            auto text = preloadTextSystem.get();
            if (text.GetLoadedGlyphCount() != text.text.graphemeCount()) {
                return;
            }
            isSystemTextLoaded = true;
        }

        if (!isTextLoaded && preloadText.hasValue()) {
            if (!gGameGlobalData.mainFont.hasValue()) {
                gGameGlobalData.mainFont.setId("DeathLovers/Fonts/Pangolin.font");
                gGameGlobalData.mainFont.ForceLoad();
            }
            TextMesh@ text = preloadText.get();
            uint loaded = 0;
            if (!isTextQueued) {
                text.SetFontPath("DeathLovers/Fonts/Pangolin.font");
                text.SetText(preloadChars);
                totalGraphemes = preloadChars.graphemeCount();
                isTextQueued = true;
            }
            loaded = text.GetLoadedGlyphCount();
            tempText = "Loading font: ";
            tempText = tempText + loaded;
            tempText = tempText + " / ";
            tempText = tempText + totalGraphemes;
            statusTextMesh.SetText(tempText);
            isTextLoaded = loaded == totalGraphemes;
            return;
        }

        uint loadedResources = 0;
        if (application.GetPlatformType() != PlatformType::Emscripten) { /// Emscripten has 4GB RAM limits 
            if (!isTexturesQueued) {
                gGameGlobalData.textures.clear();
                gGameGlobalData.textures.reserve(128);
                gGameGlobalData.music.clear();
                auto gamePath = ResourceManager::Instance().GetResPathRef().Concat("DeathLovers");
                VFS::Instance().GetFilesInDirectory(gameResources, gamePath, true, true);
                for (uint i = 0; i < gameResources.size(); i++) {
                    gameResources[i] = gameResources[i].RemoveSubPath(ResourceManager::Instance().GetResPathRef());
                    StringView path = gameResources[i];
                    if (path.ends_with(".png") || path.ends_with(".jpg")) {
                        ResourceRef<Texture> ref;
                        ref.setId(path);
                        ref.ForceLoad();
                        gGameGlobalData.textures.pushBack(ref);
                        totalResources++;
                    }
                    else if (path.starts_with("DeathLovers/Audio/music/") && (path.ends_with(".ogg") || path.ends_with(".wav") || path.ends_with(".mp3"))) {
                        ResourceRef<Sound> ref;
                        ref.setId(path);
                        ref.ForceLoad();
                        gGameGlobalData.music.pushBack(ref);
                        totalResources++;
                    }
                }
                isTexturesQueued = true;
            }

            uint loadedTextures = 0;
            for (uint i = 0; i < gGameGlobalData.textures.size(); i++) {
                if (!gGameGlobalData.textures[i].hasValue()) {
                    loadedTextures++; /// skip broken resource
                    continue;
                }
                Texture@ pTexture = gGameGlobalData.textures[i].get();
                if (pTexture.CanBeUsed()) {
                    loadedTextures++;
                }
            }

            uint loadedMusic = 0;
            for (uint i = 0; i < gGameGlobalData.music.size(); i++) {
                if (!gGameGlobalData.music[i].hasValue()) {
                    loadedMusic++; /// skip broken resource
                    continue;
                }
                Sound@ pSound = gGameGlobalData.music[i].get();
                if (pSound.CanBeUsed() || pSound.IsLoadFailed()) {
                    loadedMusic++;
                }
            }
            loadedResources = loadedTextures + loadedMusic;

            tempText = "Loading textures: " + loadedTextures + " / " + gGameGlobalData.textures.size();
            tempText = tempText + ", music: " + loadedMusic + " / " + gGameGlobalData.music.size();
            statusTextMesh.SetText(tempText);
        }

        if (loadedResources == totalResources) {
            statusTextMesh.SetText("Loading scene...");
            application.GetEngine().RunSceneGameMode("Resources/DeathLovers/Scenes/MainMenu.scene", false);
        }
    }
}
