"""Voces "transcritas": cada frase se pronuncia tal cual (en japonés leído)
en vez de sonar un trozo al azar del audio real.

1) Añade la lectura (romaji) a cada frase del reparto en
   assets/audio/voices/voice_lines.json y desactiva los clips al azar.
2) Escribe tools/_voice_jobs.json con todo lo que hay que sintetizar:
   - frases de los personajes -> assets/audio/voices/<id>/<frase>.wav
   - diálogos del modo historia -> assets/audio/story/dialogo/<clave>.wav
   - narrador -> assets/audio/story/ja/<id>.wav
3) tools/generate_transcribed_voices.ps1 los genera con las voces de Windows
   (tono y velocidad distintos para cada personaje).

    python tools/transcribed_voices.py
    powershell -ExecutionPolicy Bypass -File tools\\generate_transcribed_voices.ps1
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICES = os.path.join(ROOT, "assets", "audio", "voices")
STORY = os.path.join(ROOT, "assets", "story", "trost_story.json")

# Voz de Windows (Pablo = masculina, Laura/Helena = femeninas), tono y ritmo.
VOICE = {
    "eren_jaeger": ("Pablo", "+10%", 1.08),
    "mikasa": ("Helena", "-6%", 0.95),
    "armin": ("Laura", "-6%", 1.0),
    "jean": ("Pablo", "+2%", 1.02),
    "connie": ("Pablo", "+20%", 1.1),
    "sasha": ("Helena", "+8%", 1.08),
    "marco": ("Pablo", "+6%", 0.95),
    "reiner": ("Pablo", "-14%", 0.95),
    "bertholdt": ("Pablo", "-4%", 0.88),
    "annie": ("Laura", "-14%", 0.9),
    "thomas": ("Pablo", "+12%", 1.05),
    "ian": ("Pablo", "-6%", 1.0),
    "rico": ("Helena", "-10%", 1.0),
    "mitabi": ("Pablo", "-18%", 1.0),
    "pixis": ("Pablo", "-22%", 0.85),
    "levi": ("Pablo", "-10%", 0.95),
    "eren_titan": ("Pablo", "-30%", 0.85),
    "narrador": ("Laura", "-12%", 0.95),
}

CAST = {
    "mikasa": {
        "intro_1": "tatakae... tatakau no yo!", "hook_1": "iku.", "kill_1": "ittai. tsugi.", "kill_2": "sogu.",
        "hurt_1": "mada tatakaeru.", "gas_low_1": "gasu ga sukunai... setsuyaku shinai to.",
        "death_1": "eren... mafuraa maite kurete, arigatou.",
        "tip_1": "kono sekai wa zankoku da... soshite, totemo utsukushii.",
        "tip_2": "kateba ikiru. tatakawanakereba katenai.",
        "ability_1": "watashi wa tsuyoi... anatatachi yori tsuyoi. sugoku tsuyoi!",
    },
    "eren_jaeger": {
        "intro_1": "kuchiku shite yaru... kono yo kara ippiki nokorazu!",
        "intro_2": "ore wa chousa heidan ni haitte, kabe no soto ni ikunda!",
        "hook_1": "iku zo!", "kill_1": "ippiki yatta! tsugi da!", "kill_2": "mada da... mada tarinee!",
        "hurt_1": "kuso... konna tokoro de shineru ka!", "gas_low_1": "gasu ga... hokyuu shinee to!",
        "death_1": "kaasan...", "tip_1": "tatakawanakereba katenai!",
        "tip_2": "unaji wo soge! ichigeki de shitomero!", "ability_1": "uoooo!",
    },
    "armin": {
        "intro_1": "ochitsuke... kangaerunda. kanarazu michi wa aru.", "hook_1": "ankaa, sasatta!",
        "kill_1": "yatta... boku ni mo dekita!", "hurt_1": "gomen... ashidematoi de...",
        "gas_low_1": "gasu no nokori ga sukunai... keisan shinai to.", "death_1": "eren...",
        "tip_1": "nanika wo kaerareru no wa, nanika wo suteru koto ga dekiru hito da.",
        "tip_2": "kyojin wa ningen wo taberu koto shika kangaete inai. soko wo tsukunda.",
        "ability_1": "sakusen ga aru!",
    },
    "jean": {
        "intro_1": "ore wa... koko de shinu wake ni wa ikanee.", "hook_1": "rittai kidou, mondai nashi!",
        "kill_1": "mita ka! kore ga ore no jitsuryoku da!", "hurt_1": "chikushou...!",
        "gas_low_1": "gasu ga yabee... honbu ni modoranee to!", "death_1": "maruko... ore mo...",
        "tip_1": "nakama no ugoki wo yoku miro. hitori de tsukkomu na.", "ability_1": "zenin, ore ni tsuzuke!",
    },
    "connie": {
        "intro_1": "ore wa tensai dakara na! makasetoke!", "hook_1": "yossha, tobu ze!",
        "kill_1": "yatta zo! miteta ka, sasha!", "hurt_1": "ittee!", "gas_low_1": "yabe, gasu ga nee!",
        "death_1": "kaachan...", "tip_1": "hayasa nara makenee! ugoki maware!", "ability_1": "zenryoku de iku ze!",
    },
    "sasha": {
        "intro_1": "onaka sukimashita... demo, yarimasu!", "hook_1": "kari no jikan desu!",
        "kill_1": "shitomemashita!", "hurt_1": "itai desu...!", "gas_low_1": "gasu ga... mou arimasen!",
        "death_1": "niku...", "tip_1": "emono no ugoki wo yoku mite. suki wa kanarazu arimasu.",
        "ability_1": "mori no kariudo wo namenaide kudasai!",
    },
    "marco": {
        "intro_1": "minna, ochitsuite. issho ni ikinokorou.", "hook_1": "engo suru!",
        "kill_1": "yoshi, ittai taoshita!", "hurt_1": "daijoubu... mada tatakaeru.",
        "gas_low_1": "gasu wo setsuyaku shiyou.", "death_1": "mada... hanashitai koto ga...",
        "tip_1": "jan wa shiki ni muiteru. kimi mo nakama wo shinjite.", "ability_1": "minna, sukoshi yasunde!",
    },
    "reiner": {
        "intro_1": "ore ga mae ni deru. omaera wa ushiro wo tanomu.", "hook_1": "iku zo.",
        "kill_1": "ittai shitometa.", "hurt_1": "kono teido... nan to mo nai.", "gas_low_1": "gasu ga kiresou da.",
        "death_1": "ore wa... senshi...", "tip_1": "heishi nara, saigo made tatakai nuke.",
        "ability_1": "ore no karada wa kantan ni wa kowarenai!",
    },
    "bertholdt": {
        "intro_1": "boku mo, iku yo.", "hook_1": "un.", "kill_1": "yatta.", "hurt_1": "u...!",
        "gas_low_1": "gasu ga... sukunai.", "death_1": "rainaa...",
        "tip_1": "takai tokoro kara neraeba, unaji wa mieru.", "ability_1": "atsui.",
    },
    "annie": {
        "intro_1": "betsu ni. yaru dake da yo.", "hook_1": "fun.", "kill_1": "owari.", "hurt_1": "tsu...",
        "gas_low_1": "gasu ga kireru... mendou da ne.", "death_1": "otousan.",
        "tip_1": "ashi wo neraeba, dekai no mo taoreru.", "ability_1": "soko.",
    },
    "thomas": {
        "intro_1": "eren, ore mo issho ni tatakau zo!", "hook_1": "iku zo!", "kill_1": "yatta, yatta zo!",
        "hurt_1": "u, uwaa!", "gas_low_1": "gasu ga sukunai...!", "death_1": "eren... tasuke...",
        "tip_1": "kikoushu ni ki wo tsukero! ugoki ga yomenai!", "ability_1": "makeru mon ka!",
    },
    "ian": {
        "intro_1": "seiei han, haichi ni tsuke!", "hook_1": "zenshin!", "kill_1": "ittai haijo!",
        "hurt_1": "mada da... mochikotaero!", "gas_low_1": "gasu zanryou wazuka!",
        "death_1": "sakusen wo... tsuzukero...",
        "tip_1": "nakama ga hikitsukete iru aida ni, kakujitsu ni unaji wo nerae.", "ability_1": "seiei han, tsuzuke!",
    },
    "rico": {
        "intro_1": "meirei wa zettai da. ki wo nuku na.", "hook_1": "iku.", "kill_1": "ittai. tsugi.",
        "hurt_1": "mada yareru.", "gas_low_1": "gasu ga sukunai. hokyuu suru.", "death_1": "koko made ka.",
        "tip_1": "kanjou de ugoku na. nakama no shi wo muda ni suru na.", "ability_1": "endan wo ageru!",
    },
    "mitabi": {
        "intro_1": "oretachi ga kyojin wo hikitsukeru! makasero!", "hook_1": "kocchi da, dekabutsu!",
        "kill_1": "ittai shitometa zo!", "hurt_1": "gu...!", "gas_low_1": "gasu ga... kabegiwa made motsu ka?",
        "death_1": "ato wa... tanonda...",
        "tip_1": "kabegiwa ni sasoikome. kyojin wa hito no ooi hou ni yotte kuru.", "ability_1": "zenbu kocchi ni koi!",
    },
    "pixis": {
        "intro_1": "sate, wakamonotachi yo. jinrui no hangeki wo hajimeyou ka.",
        "hook_1": "toshiyori ni wa kotaeru nou.", "kill_1": "hou, migoto ja.",
        "hurt_1": "madamada wakai mono ni wa maken zo.", "gas_low_1": "sake mo gasu mo, kireru to komaru nou.",
        "death_1": "jinrui wo... tanonda zo...",
        "tip_1": "kyojin ni kuwareru kyoufu wo, kazoku ni ajiwawasetai ka?", "ability_1": "zenin, kike! kore wa meirei ja!",
    },
}

DIALOGUE = {
    "mikasa_p": "eren, anata ga chousa heidan ni iku nara, watashi mo iku.",
    "mikasa_c3": "watashi wa... tsuyoi. dakara, tatakau!",
    "mikasa_c4": "eren wa watashi ga mamoru.",
    "jean_p": "ore wa kenpeidan ni haitte, naichi de anzen ni kurasunda.",
    "eren_p": "naichi ni nigeru no ka? ore wa chousa heidan ni hairu.",
    "armin_p": "eren... boku mo issho ni iku yo.",
    "salute": "shinzou wo sasageyo!",
    "thomas_c1": "eren, hontou ni chousa heidan ni iku no ka?",
    "connie_c1": "na, nanda ima no... kaminari ka?",
    "sasha_c1": "mon ga... mon ga kowasaremashita!",
    "eren_c1": "aitsu da...! oretachi no kokyou wo ubatta yatsu da! kondo wa nigasanee!",
    "eren_c2": "dai sanjuuyon han, zenshin! kyojin wo ippiki mo toosu na!",
    "thomas_c2": "eren, kikoushu da! uwaaa!",
    "eren_c2b": "toomasu! ...kuchiku shite yaru! ippiki nokorazu!",
    "armin_c2": "eren! ereeen!",
    "jean_c3": "oi... ano kyojin, kyojin wo koroshiteru zo!",
    "armin_c3": "ano kyojin wo riyou sureba, hokyuujo ni haireru kamoshirenai!",
    "marco_c3": "minna, ima da! hokyuujo e!",
    "reiner_c3": "ano kyojin... ittai nanimono nanda.",
    "pixis_c4": "heishi shokun! kono sakusen de, wareware wa hajimete kyojin kara ryoudo wo ubaikaesu!",
    "rico_c4": "aitsu ga bousou shitara, sono toki wa watashitachi ga shimatsu suru.",
    "ian_c4": "han in wa eren wo mamore! inochi ni kaete mo da!",
    "mitabi_c4": "kyojin wo kabegiwa e hikitsukero! iwa ni chikazukeru na!",
    "eren_c4": "kono iwa de... mon wo fusagu!",
    "rico_c4b": "sakusen seikou da...! kiiro no endan wo agero!",
    "levi_c5": "chi... hidee arisama da. oi, gaki. soko wo ugoku na.",
    "levi_end": "chousa heidan, seizonsha wo sagase. sore to, sono gaki wo hakobe.",
}

NARRATION = {
    "p1": "happyaku gojuu nen. hyaku nen mae, jinrui wa kyojin kara nogareru tame, maria, roze, shiina, sanjuu no kyodai na kabe no naka ni tojikomotta.",
    "p2": "hyaku nen no heiwa ga tsuzuita. da ga go nen mae, rokujuu meetoru kyuu no kyojin ga shiganshina no mon wo yaburi, wooru maria wa kanraku shita.",
    "p3": "kyou, dai hyaku yon ki kunren heidan ga sotsugyou wo mukaeru. karera wa jinrui no tame ni shinzou wo sasageru koto wo chikatta.",
    "p4": "sono naka ni, haha wo kyojin ni kuware, subete no kyojin wo kuchiku suru to chikatta shounen, eren yeegaa ga ita.",
    "c1a": "yokuasa, eren no han wa torosuto ku no kabe no ue de koteihou no seibi wo shite ita.",
    "c1b": "harewatatta sora ni raikou ga hashiru. soshite, hifu no nai kyodai na te ga kabe wo tsukanda.",
    "c1c": "go nen buri ni, chou oogata kyojin ga arawareta no da.",
    "c1d": "sono hitokeri de, torosuto ku no mon wa konagona ni kudakechitta.",
    "c1e": "da ga eren ga unaji ni sematta shunkan, chou oogata kyojin wa jouki to natte kieta. shiganshina no toki to onaji you ni.",
    "c2a": "ana kara kyojin ga tsugitsugi to shinnyuu shita. kunrenhei tachi wa juumin no hinan ga owaru made zen ei wo mamoru you meijirareta.",
    "c2b": "dai sanjuuyon han wa zensen e tobidashita. saisho ni gisei to natta no wa toomasu wagunaa datta.",
    "c2c": "eren wa kyojin no kuchi kara arumin wo sukuidashita. da ga, mizukara wa nogarerarenakatta.",
    "c2d": "eren yeegaa wa, kyojin ni kuwareta.",
    "c3a": "gasu no tsukita kunrenhei tachi wa, kyojin ni kakomareta hokyuujo no mae de tachioujou shite ita.",
    "c3b": "sono toki, dare mo yosou shinakatta mono ga arawareta. kyojin wo karu kyojin da.",
    "c3c": "chikara tsukita sono kyojin no unaji kara arawareta no wa, ikite ita eren yeegaa datta.",
    "c4a": "chuuton heidan wa kare wo kyoui to minashita. da ga, dotto pikushisu shirei wa kare ni kibou wo miidashita.",
    "c4b": "sakusen wa kou da. kyojinka shita eren ga ooiwa wo hakobi, mon no ana wo fusagu.",
    "c4c": "ian diitorihhi no han ga eren wo goei shi, riko to mitabi no han ga inochi wo kakete kyojin wo hikitsukeru.",
    "c4d": "ippo, mata ippo. ooiwa wo seotta eren wa kyojin no aida wo susumi, tsui ni mon wo fusaida.",
    "c4e": "riko ga kiiro no endan wo uchiageta. jinrui ga hajimete, kyojin kara ryoudo wo dakkan shita shunkan datta.",
    "c5a": "chikara wo tsukaihatashita eren wa, kyojin no unaji ni torawareta mama ugokenai. soko e nitai no kyojin ga semaru.",
    "c5b": "sono toki, chousa heidan ga kikan shita. sentou ni tatsu no wa, ribai heishichou.",
    "c5c": "torosuto ku wa dakkan sareta. da ga, eren no chikara no nazo wa, mada hajimatta bakari datta.",
    "fail": "sakusen shippai. mou ichido idome.",
}


def spanish_reading(romaji: str) -> str:
    """Romaji escrito para que una voz española lo pronuncie como japonés."""
    s = romaji.lower()
    s = re.sub(r"(?<![sc])h", "j", s)        # h japonesa ~ j española
    s = s.replace("j", "\u0001")             # protege la j española recién puesta
    s = re.sub(r"\u0001(?=[aeiou])", "j", s)
    s = s.replace("\u0001", "j")
    s = re.sub(r"\by(?=[aeiou])", "y", s)
    s = s.replace("ge", "gue").replace("gi", "gui")
    s = s.replace("wa", "ua").replace("wo", "o").replace("we", "ue")
    s = s.replace("z", "s").replace("v", "b")
    s = s.replace("ou", "oo").replace("uu", "u")
    s = re.sub(r"([kptsgbdm])\1", r"\1", s)  # consonantes dobles
    return s


def fix_japanese_j(romaji: str) -> str:
    # La "j" del romaji (ja, ji, jo) suena como la "y" española, no como la j.
    return re.sub(r"j", "y", romaji)


def reading(romaji: str) -> str:
    return spanish_reading(fix_japanese_j(romaji))


def main():
    jobs = []
    path = os.path.join(VOICES, "voice_lines.json")
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    for cid, lines in CAST.items():
        prof = data.get(cid)
        if prof is None:
            continue
        prof["prefer_clips"] = False
        prof["voice_note"] = "Frases pronunciadas a partir del texto (tools/transcribed_voices.py); los clips reales quedan como referencia."
        voice = VOICE[cid]
        for lid, romaji in lines.items():
            if lid not in prof["lines"]:
                continue
            prof["lines"][lid]["romaji"] = romaji
            jobs.append({"out": "assets/audio/voices/%s/%s.wav" % (cid, lid), "voice": voice[0],
                         "pitch": voice[1], "rate": voice[2], "text": reading(romaji)})
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent="\t")

    with open(STORY, encoding="utf-8") as f:
        story = json.load(f)
    for key, romaji in DIALOGUE.items():
        line = story["dialogue"].get(key)
        if line is None:
            continue
        who = line.get("who", "levi")
        voice = VOICE.get(who, VOICE["levi"])
        line["romaji"] = romaji
        line["voice"] = "res://assets/audio/story/dialogo/%s.wav" % key
        jobs.append({"out": "assets/audio/story/dialogo/%s.wav" % key, "voice": voice[0], "pitch": voice[1],
                     "rate": voice[2], "text": reading(romaji), "titan": who == "eren_titan"})
    # Líneas añadidas al guion con su romaji (escenas nuevas): también se sintetizan.
    for key, line in story["dialogue"].items():
        if key in DIALOGUE or not line.get("romaji"):
            continue
        who = line.get("who", "levi")
        voice = VOICE.get(who, VOICE["levi"])
        line["voice"] = "res://assets/audio/story/dialogo/%s.wav" % key
        jobs.append({"out": "assets/audio/story/dialogo/%s.wav" % key, "voice": voice[0], "pitch": voice[1],
                     "rate": voice[2], "text": reading(line["romaji"]), "titan": who == "eren_titan"})
    for nid, line in story["narration"].items():
        if nid in NARRATION or not isinstance(line, dict) or not line.get("romaji"):
            continue
        v = VOICE["narrador"]
        jobs.append({"out": "assets/audio/story/ja/%s.wav" % nid, "voice": v[0], "pitch": v[1],
                     "rate": v[2], "text": reading(line["romaji"])})
    for nid, romaji in NARRATION.items():
        if nid in story["narration"]:
            story["narration"][nid]["romaji"] = romaji
            v = VOICE["narrador"]
            jobs.append({"out": "assets/audio/story/ja/%s.wav" % nid, "voice": v[0], "pitch": v[1],
                         "rate": v[2], "text": reading(romaji)})
    with open(STORY, "w", encoding="utf-8", newline="\n") as f:
        json.dump(story, f, ensure_ascii=False, indent="\t")

    with open(os.path.join(ROOT, "tools", "_voice_jobs.json"), "w", encoding="utf-8") as f:
        json.dump(jobs, f, ensure_ascii=False, indent=1)
    print("frases a generar:", len(jobs))
    print("ejemplo:", jobs[0]["text"], "|", reading(NARRATION["p1"]))


if __name__ == "__main__":
    main()
