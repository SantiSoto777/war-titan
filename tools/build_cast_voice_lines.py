"""Añade a assets/audio/voices/voice_lines.json un perfil de voz por cada
personaje del reparto (frases reales cortadas con tools/split_cast_voices.ps1
+ textos en español/japonés por evento: intro, gancho, baja, herido, gas,
muerte, consejo y habilidad).

    python tools/build_cast_voice_lines.py
"""
import json
import os
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICES = os.path.join(ROOT, "assets", "audio", "voices")
JSON_PATH = os.path.join(VOICES, "voice_lines.json")

PORTRAITS = {
    "mikasa": "MIKASA CHARACTER.jpg",
    "eren_jaeger": "EREN CHILD CHARACTER.jpg", "armin": "ARMIN CHARACTER.jpg", "jean": "JEAN CHARACTER.jpg",
    "connie": "CONNIE CHARACTER.jpg", "sasha": "SASHA CHARACTER.jpg", "marco": "MARCO CHARACTER.jpg",
    "reiner": "REINER CHARACTER.jpg", "bertholdt": "BERTHOLD CHARACTER.jpg", "annie": "ANNIE CHARACTER.jpg",
    "thomas": "THOMAS CHARACTER.jpg", "ian": "IAN CHARACTER.jpg", "rico": "RIKO CHARACTER.jpg",
    "mitabi": "MITABI CHARACTER.jpg", "pixis": "PIXIS CHARACTER.jpg",
}
NAMES = {
    "mikasa": "MIKASA ACKERMAN",
    "eren_jaeger": "EREN JAEGER", "armin": "ARMIN ARLERT", "jean": "JEAN KIRSTEIN", "connie": "CONNIE SPRINGER",
    "sasha": "SASHA BLOUSE", "marco": "MARCO BOTT", "reiner": "REINER BRAUN", "bertholdt": "BERTHOLDT HOOVER",
    "annie": "ANNIE LEONHART", "thomas": "THOMAS WAGNER", "ian": "IAN DIETRICH", "rico": "RICO BRZENSKA",
    "mitabi": "MITABI JARNACH", "pixis": "DOT PIXIS",
}

# (evento, ja, es) — varias por evento.
LINES = {
    "mikasa": [
        ("intro", "戦え…戦うのよ！", "¡Lucha…! ¡Tienes que luchar!"),
        ("hook", "行く。", "Voy."),
        ("kill", "一体。次。", "Uno. El siguiente."),
        ("kill", "削ぐ。", "Lo corto."),
        ("hurt", "…まだ戦える。", "…Aún puedo luchar."),
        ("gas_low", "ガスが少ない…節約しないと。", "Me queda poco gas… tengo que ahorrarlo."),
        ("death", "エレン…マフラー巻いてくれて、ありがとう。", "Eren… gracias por ponerme la bufanda."),
        ("tip", "この世界は残酷だ…そして、とても美しい。", "Este mundo es cruel… y también muy hermoso."),
        ("tip", "勝てば生きる。戦わなければ勝てない。", "Si ganas, vives. Si no luchas, no puedes ganar."),
        ("ability", "私は強い…あなた達より強い。すごく強い！", "Soy fuerte… más que todos vosotros. ¡Muchísimo más!"),
    ],
    "eren_jaeger": [
        ("intro", "駆逐してやる…この世から一匹残らず！", "Los voy a exterminar… ¡a todos y cada uno!"),
        ("intro", "俺は調査兵団に入って、壁の外に行くんだ！", "¡Entraré en la Exploración y saldré fuera de las murallas!"),
        ("hook", "行くぞ！", "¡Vamos!"),
        ("kill", "一匹やった！ 次だ！", "¡Uno menos! ¡El siguiente!"),
        ("kill", "まだだ…まだ足りねえ！", "Aún no… ¡no es suficiente!"),
        ("hurt", "くそっ…こんなところで死ねるか！", "Maldita sea… ¡no puedo morir aquí!"),
        ("gas_low", "ガスが…補給しねえと！", "El gas… ¡tengo que recargar!"),
        ("death", "母さん…", "Mamá…"),
        ("tip", "戦わなければ勝てない！", "¡Si no luchas, no puedes ganar!"),
        ("tip", "うなじを削げ！ 一撃で仕留めろ！", "¡Corta la nuca! ¡Acaba de un solo golpe!"),
        ("ability", "うおおおおっ！", "¡¡Aaaaah!!"),
    ],
    "armin": [
        ("intro", "落ち着け…考えるんだ。必ず道はある。", "Calma… piensa. Siempre hay una salida."),
        ("hook", "アンカー、刺さった！", "¡Anclaje fijado!"),
        ("kill", "やった…僕にもできた！", "¡Lo hice… yo también puedo!"),
        ("hurt", "ごめん…足手まといで…", "Perdón… solo soy un estorbo…"),
        ("gas_low", "ガスの残りが少ない…計算しないと。", "Me queda poco gas… tengo que calcularlo."),
        ("death", "エレン…", "Eren…"),
        ("tip", "何かを変えられるのは、何かを捨てることができる人だ。", "Quien puede cambiar algo es quien es capaz de sacrificar algo."),
        ("tip", "巨人は人間を食べることしか考えていない。そこを突くんだ。", "Los titanes solo piensan en comer. Aprovéchalo."),
        ("ability", "作戦がある！", "¡Tengo un plan!"),
    ],
    "jean": [
        ("intro", "俺は…ここで死ぬわけにはいかねえ。", "Yo… no puedo morir aquí."),
        ("hook", "立体機動、問題なし！", "¡Equipo de maniobras, todo en orden!"),
        ("kill", "見たか！ これが俺の実力だ！", "¡¿Lo has visto?! ¡Esto es lo que valgo!"),
        ("hurt", "ちくしょう…！", "¡Mierda…!"),
        ("gas_low", "ガスがやべえ…本部に戻らねえと！", "El gas está fatal… ¡hay que volver al cuartel!"),
        ("death", "マルコ…俺も…", "Marco… yo también…"),
        ("tip", "仲間の動きをよく見ろ。一人で突っ込むな。", "Fíjate en tus compañeros. No te lances solo."),
        ("ability", "全員、俺に続け！", "¡Todos, seguidme!"),
    ],
    "connie": [
        ("intro", "俺は天才だからな！ 任せとけ！", "¡Soy un genio! ¡Déjamelo a mí!"),
        ("hook", "よっしゃ、飛ぶぜ！", "¡Allá voy, a volar!"),
        ("kill", "やったぞ！ 見てたか、サシャ！", "¡Lo hice! ¿Lo has visto, Sasha?"),
        ("hurt", "痛ってえ！", "¡Ay, cómo duele!"),
        ("gas_low", "やべっ、ガスがねえ！", "¡Ostras, me quedo sin gas!"),
        ("death", "母ちゃん…", "Mamá…"),
        ("tip", "速さなら負けねえ！ 動き回れ！", "¡En velocidad no me gana nadie! ¡No dejes de moverte!"),
        ("ability", "全力で行くぜ！", "¡A toda velocidad!"),
    ],
    "sasha": [
        ("intro", "お腹すきました…でも、やります！", "Tengo hambre… ¡pero lo haré!"),
        ("hook", "狩りの時間です！", "¡Hora de cazar!"),
        ("kill", "仕留めました！", "¡Lo he cazado!"),
        ("hurt", "痛いです…！", "¡Me duele…!"),
        ("gas_low", "ガスが…もうありません！", "El gas… ¡ya no queda!"),
        ("death", "肉…", "Carne…"),
        ("tip", "獲物の動きをよく見て。隙は必ずあります。", "Observa a la presa. Siempre deja un hueco."),
        ("ability", "森の狩人をなめないでください！", "¡No subestimes a una cazadora del bosque!"),
    ],
    "marco": [
        ("intro", "みんな、落ち着いて。一緒に生き残ろう。", "Tranquilos todos. Saldremos de esta juntos."),
        ("hook", "援護する！", "¡Te cubro!"),
        ("kill", "よし、一体倒した！", "¡Bien, uno abatido!"),
        ("hurt", "大丈夫…まだ戦える。", "Estoy bien… aún puedo luchar."),
        ("gas_low", "ガスを節約しよう。", "Hay que ahorrar gas."),
        ("death", "まだ…話したいことが…", "Aún… tenía cosas que decir…"),
        ("tip", "ジャンは指揮に向いてる。君も仲間を信じて。", "Jean sirve para mandar. Tú confía en tus compañeros."),
        ("ability", "みんな、少し休んで！", "¡Todos, recuperad el aliento!"),
    ],
    "reiner": [
        ("intro", "俺が前に出る。お前らは後ろを頼む。", "Yo voy delante. Vosotros cubrid la retaguardia."),
        ("hook", "行くぞ。", "Vamos."),
        ("kill", "一体仕留めた。", "Uno menos."),
        ("hurt", "この程度…なんともない。", "Esto… no es nada."),
        ("gas_low", "ガスが切れそうだ。", "Me estoy quedando sin gas."),
        ("death", "俺は…戦士…", "Yo soy… un guerrero…"),
        ("tip", "兵士なら、最後まで戦い抜け。", "Si eres soldado, lucha hasta el final."),
        ("ability", "俺の体は簡単には壊れない！", "¡Mi cuerpo no se rompe tan fácilmente!"),
    ],
    "bertholdt": [
        ("intro", "…僕も、行くよ。", "…Yo también voy."),
        ("hook", "うん。", "Sí."),
        ("kill", "…やった。", "…Lo conseguí."),
        ("hurt", "うっ…！", "¡Ugh…!"),
        ("gas_low", "ガスが…少ない。", "El gas… se acaba."),
        ("death", "ライナー…", "Reiner…"),
        ("tip", "高い所から狙えば、うなじは見える。", "Desde arriba se ve bien la nuca."),
        ("ability", "…熱い。", "…Qué calor."),
    ],
    "annie": [
        ("intro", "…別に。やるだけだよ。", "…Me da igual. Solo hay que hacerlo."),
        ("hook", "…ふん。", "…Hmph."),
        ("kill", "…終わり。", "…Se acabó."),
        ("hurt", "…っ。", "…Tch."),
        ("gas_low", "ガスが切れる…面倒だね。", "Se me acaba el gas… qué fastidio."),
        ("death", "…お父さん。", "…Papá."),
        ("tip", "足を狙えば、でかいのも倒れる。", "Si apuntas a las piernas, hasta los grandes caen."),
        ("ability", "…そこ。", "…Ahí."),
    ],
    "thomas": [
        ("intro", "エレン、俺も一緒に戦うぞ！", "¡Eren, yo también lucharé contigo!"),
        ("hook", "行くぞ！", "¡Vamos!"),
        ("kill", "やった、やったぞ！", "¡Lo hice, lo hice!"),
        ("hurt", "う、うわあっ！", "¡Aaah!"),
        ("gas_low", "ガスが少ない…！", "¡Me queda poco gas…!"),
        ("death", "エレン…助け…", "Eren… ayúda…"),
        ("tip", "奇行種に気をつけろ！ 動きが読めない！", "¡Cuidado con los anormales! ¡No se puede prever lo que hacen!"),
        ("ability", "負けるもんか！", "¡No pienso perder!"),
    ],
    "ian": [
        ("intro", "精鋭班、配置につけ！", "¡Escuadrón de élite, a vuestros puestos!"),
        ("hook", "前進！", "¡Adelante!"),
        ("kill", "一体排除！", "¡Uno eliminado!"),
        ("hurt", "まだだ…持ちこたえろ！", "Aún no… ¡aguantad!"),
        ("gas_low", "ガス残量わずか！", "¡Queda poco gas!"),
        ("death", "作戦を…続けろ…", "Seguid… con la operación…"),
        ("tip", "仲間が引きつけている間に、確実にうなじを狙え。", "Mientras otros los distraen, ve a por la nuca sin fallar."),
        ("ability", "精鋭班、続け！", "¡Élite, conmigo!"),
    ],
    "rico": [
        ("intro", "命令は絶対だ。気を抜くな。", "Las órdenes son absolutas. No bajes la guardia."),
        ("hook", "行く。", "Voy."),
        ("kill", "一体。次。", "Uno. El siguiente."),
        ("hurt", "っ…まだやれる。", "Tch… aún puedo."),
        ("gas_low", "ガスが少ない。補給する。", "Poco gas. Voy a recargar."),
        ("death", "…ここまでか。", "…Hasta aquí."),
        ("tip", "感情で動くな。仲間の死を無駄にするな。", "No actúes por impulso. Que la muerte de los compañeros no sea en vano."),
        ("ability", "煙弾を上げる！", "¡Lanzo la bengala!"),
    ],
    "mitabi": [
        ("intro", "俺たちが巨人を引きつける！ 任せろ！", "¡Nosotros atraeremos a los titanes! ¡Déjanoslo!"),
        ("hook", "こっちだ、デカブツ！", "¡Por aquí, grandullón!"),
        ("kill", "一体仕留めたぞ！", "¡Uno abatido!"),
        ("hurt", "ぐっ…！", "¡Agh…!"),
        ("gas_low", "ガスが…壁際まで持つか？", "El gas… ¿llegaré hasta la muralla?"),
        ("death", "あとは…頼んだ…", "Os lo dejo… a vosotros…"),
        ("tip", "壁際に誘い込め。巨人は人の多い方に寄ってくる。", "Llévalos hacia la muralla. Van donde hay más gente."),
        ("ability", "全部こっちに来い！", "¡Venid todos a por mí!"),
    ],
    "pixis": [
        ("intro", "さて、若者たちよ。人類の反撃を始めようか。", "Bien, jóvenes. Empecemos el contraataque de la humanidad."),
        ("hook", "年寄りにはこたえるのう。", "Esto le cuesta a un viejo."),
        ("kill", "ほう、見事じゃ。", "Oh, espléndido."),
        ("hurt", "まだまだ若い者には負けんぞ。", "Todavía no me ganan los jóvenes."),
        ("gas_low", "酒もガスも、切れると困るのう。", "Ni el licor ni el gas deben faltar."),
        ("death", "人類を…頼んだぞ…", "La humanidad… os la confío…"),
        ("tip", "巨人に食われる恐怖を、家族に味わわせたいか？", "¿Queréis que vuestras familias sientan el miedo a ser devoradas?"),
        ("ability", "全員、聞け！ これは命令じゃ！", "¡Escuchad todos! ¡Es una orden!"),
    ],
}


def clip_seconds(path):
    with wave.open(path) as w:
        return w.getnframes() / float(w.getframerate())


def main():
    with open(JSON_PATH, encoding="utf-8") as f:
        data = json.load(f)
    for cid, lines in LINES.items():
        folder = os.path.join(VOICES, cid)
        clips = []
        if os.path.isdir(folder):
            for name in sorted(os.listdir(folder)):
                if name.startswith("real_") and name.endswith(".wav"):
                    secs = clip_seconds(os.path.join(folder, name))
                    if 0.6 <= secs <= 6.0:
                        clips.append(name[:-4])
        clips = clips[:24]
        events, entries = {}, {}
        counts = {}
        for ev, ja, es in lines:
            counts[ev] = counts.get(ev, 0) + 1
            lid = "%s_%d" % (ev, counts[ev])
            events.setdefault(ev, []).append(lid)
            entries[lid] = {"ja": ja, "es": es}
        data[cid] = {
            "name": NAMES[cid],
            "portrait": "res://assets/ui/retratos/" + PORTRAITS[cid],
            "portrait_fallback": "res://assets/ui/retratos/cast/%s.png" % cid,
            "voice": {"pitch": 1.0},
            "prefer_clips": bool(clips),
            "voice_clips": clips,
            "events": events,
            "lines": entries,
        }
        print("%-12s frases=%d clips=%d" % (cid, len(entries), len(clips)))
    with open(JSON_PATH, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent="\t")


if __name__ == "__main__":
    main()
