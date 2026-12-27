"""Put back the question marks the English Ibn Kathir lost.

Its published text has 20 of them in nine million letters: "(What are they asking about About the great news,)", "Who was he
He said" (found 2026-12-26). The mark is gone and nothing stands in its place, so a question is known by three things: it
opens as one ("What is", "Do you", "Have they not"), it never comes to a full stop, and it runs into what closes it: a
bracket, a quotation mark, the end of its line, or a sentence that begins with a capital. A sentence that ends in a full
stop of its own is never touched, nor a relative clause ("Allah, Who created you"), nor "Had it been" and "Do not".

`asked(text)` gives the text with its marks; asked twice, it is the same. Called by tafsir_english_slips.py. NOT_ASKED and ASKED
are the ones the rule gets wrong, read by hand.

To read them in their sentences: python3 Scripts/tafsir_english_slips.py --show
"""
import re

AUX = r"(?:Is|Are|Was|Were|Do|Does|Did|Have|Has|Had|Shall|Will|Would|Should|Can|Could|Am)"
SUBJECT = (r"(?:not |then |there |it |It |he |she |they |you |we |I |He |We |this |This |these |those |that |any |anyone |anything |man |mankind |my |My |"
           r"your |Your |their |our |Our |his |His |her |someone |one |all |people |every |everyone |either |none |some |such |other |the |a |an |[A-Z][a-z`'-]+ )")
WH = (r"(?:Who|What|Where|When|Why|How|Which|Whom|Whose|By what|From where|With what|To whom|For whom|Until when|Since when|On what|In what|"
      r"About what|For what|Of what|To what)")
VERB = (r"(?:is|are|was|were|do|does|did|have|has|had|shall|will|would|should|can|could|then|else|about|if|made|makes|created|sent|gives|told|taught|"
        r"many|much|long|often|come|kind|way|land|day|month|deeds?|people|hour|not|of|prevents|prevented|caused|causes|brought|brings|provides|"
        r"other|good|type|sort|matter|excuse|things?|more|better|among|excellent|happened|benefit|surah|Surah|Ayah|verse|one|two|part|hinders|"
        r"said|saved|gave|answers|responds|guides|knows|owns|killed|broke|wronged|ails|deceived|misled|drives|turned|seduced|delayed|kept|stopped|stops|"
        r"led|leads|Prophet|city|house|tribe|river|valley)\b")
LEAD = r"(?:(?:And|Then|So|But|Or|Nay|Yes|Now|Nor|Indeed|Verily|O [A-Za-z`' -]{2,40}),? )?"
OPENS = re.compile(rf"(?:(?<=[.!,:;?)]\s)|(?<=[(\[\"`'“‘«])|(?<=\n)|(?<=[a-zA-Z`'ﷺ)] )|\A){LEAD}(?:{WH}(?:'s)? (?:{VERB}|(?:do|did|does|wo|ca|should|is|are|was|have|has|would)n't )|{AUX}(?:n't)? {SUBJECT})")
LOWER = re.compile(r"(?:(?<=[,:] [`\"'(])|(?<=mean, )|(?<=means, )|(?<=meaning, )|(?<=meaning: )|(?<=means: ))(?:what|who|how|why|where|when|which|do|does|did|is|are|was|have|has|will|would|can|could|should|shall) "
                   r"(?:is|are|was|were|do|does|did|have|has|had|will|would|should|can|could|made|makes|then|it|this|that|there|they|you|we|he|she|I|He|We|not|kind|the|many|much|long|else) ")
NEVER = re.compile(r"(?:[Dd]o not (?!they |you |we |I )|Do (?:it|this|that|so) |Had (?!not? ?(?:you|he|they) |I not |he not |they not )|Would that |Were (?:it|I|he|they|we|you|We|this|there|the|she|that) |"
                   r"Should (?:you|he|she|they|we|it|any|the|this|a|Allah) |When (?!will|is|are|was|did|do|does|shall|can)|Have (?:Taqwa|mercy|Mercy|patience|faith|Faith|no) |What is (?:meant|correct|intended|apparent|obvious) |What happened is |"
                   r"Whose? (?:is|are|was|were|has|have|had) (?:then )?(?:over|able|capable|worthy|perfect|neither|above|independent|in charge) )")
STATED = re.compile(r"when (?!will |is |are |was |did |do |does |shall |can )|what (?:will make|[Hh]e |it |they |we |I |you )|who (?:is patient|will not|do not|does not)|how many We|which will|is the |are the ")
SAY = (r"(?:said|says|replied|answered|asked|recited|commented|told|went|then|also|mentioned|explained|responded|meant|means|was|is|were|are|has|have|had|will|"
       r"would|did|does|do|came|looked|kept|remained|wept|informed|thought|saw|heard|took|used|made|gave|sent|knows|shall|can|cannot|could|may|might|should|must|"
       r"know|swear|found|feared|began|started|turned|left|read|ordered|commanded|laughed|smiled|stood|brought|put|never|only|surely|certainly|indeed|not|"
       r"bear|love|hope|seek|testify|fear|believe|think|am)\b")
ASKS = rf"(?:(?:Or|And|Then|So|But),? )?(?:(?:What|Where|Why|How|Which|Whose)(?:'s)? (?:{VERB}|[a-z]+n't )|What an? |Who (?:is|are|was|were|will|then|else|can) (?:it|he|she|they|you|this|that|these|those|the|your|my|I|we|more|better|among|can) ?|{AUX}(?:n't)? {SUBJECT})"
CLEAR = rf"(?:{ASKS}|(?:He|She|They|I|We|You|Allah|The (?:Prophet|Messenger of Allah)(?: ﷺ)?) (?:said|replied|answered|says|then said|asked|recited|commented|responded|told) ?|It (?:is|was|means) |This (?:is|was|Ayah|means|Hadith) |For He is |Nay|No,|Yes,|By Allah|By the One)"
BEGINS = re.compile(rf"(?<=[a-z)'\"`ﷺ0-9]) (?=(?P<next>{CLEAR}|(?:(?:He|She|They|I|You|It|This|That|These|Those|There|People|Some|Allah|(?!Wh|We |Qur'an |Ayah |Surah )[A-Z][a-z`'-]+(?: bin [A-Z`][a-z`'-]+)?) {SAY}|We (?!have )(?:{SAY})|The [A-Za-z]"
                    rf"|(?:Then|So|And|But|By|No|Yes|Nay|If|Verily|Indeed|Say|Surely|Certainly|Therefore|Thus|Hence|Rather|Because|Meaning|Here|In|For|As|When|After|Whoever|Or)(?![\w'`-])|O [^.?\n]{{2,40}}!)"
                    rf"|[`\"“](?:I|We|He|She|O|You|They|It|This|There|No|Yes|By|What|Why|If|Do|Is|Are|Did) ))")
CLOSED = re.compile(rf"(?:{CLEAR})")
SMALL = (r"that|what|if|of|until|when|and|with|than|as|which|how|because|so|or|before|after|while|where|by|to|from|in|on|for|but|the|a|an|is|are|was|were|be|not|no|"
         r"whether|why|unless|though|although|since|did|do|does|has|had|have|will|would|shall|can|could|should|into|over|under|named|bin|Ibn|son|O|my|My|your|Your|his|His|our|"
         r"Our|whenever|whom|What|their|her|its|And|For|This|If|Every|While|Who|Whom|Or|But|Then|yet|also|only|just")
RUNS_ON = re.compile(rf"(?:(?<![A-Za-z])(?:{SMALL})|[,:;-])$")                                          # no question ends on these
HALF = re.compile(r"(?<![A-Za-z])(?:one|One|Him|him|He|he|Lord|Allah|except|besides|like|against|upon|who|think|thought|know|knew|said|say|says|see|unto|swear|between|save|called|mean|means|surah|"      # nor on
                  r"Surah|Prophet|Companion|Messenger|saying|believe|claim|whatever|much|many|breast|everything|all|anything|each|perhaps|wish|thanking|refused|generations|them|about|people|those|day|Day|time|place|way|whom|Banu|Abu|Umm|Al)$")      # these, unless what follows is CLEAR
STOPS = re.compile(r"[.!;?]|\n|[)\]»](?=[\W\d]|$)|[\"”](?=\W|$)|(?<=[a-zA-Z)0-9ﷺ ])'(?=[\s).,;!\"]|$)|(?<=[a-zA-Z)0-9ﷺ ])’(?=[\s).,;!]|$)")
RELATIVE = re.compile(r"(?:And |So |Then )?Who(?:m|se)? ")
NOT_ASKED = (                                                                                              # an ayah that begins with "Who", and tells
    "Who made the angels messengers", "Who sent down the criterion", "Who knows the secret", "Who has sanctified it", "Who made everything He",
    "Who created the heavens and the earth in Six Days", "Who has created all the pairs", "And Who has created all the pairs", "Who has created death and life")
ASKED = {
    "Will you help me in wealth What Allah": "Will you help me in wealth? What Allah",
    "with space between them There are two views": "with space between them? There are two views",
    "Who created the heavens Who created the earth Who created the mountains": "Who created the heavens? Who created the earth? Who created the mountains",
    "What are they asking about About the great news": "What are they asking about? About the great news",
    "what are they asking about They are asking": "what are they asking about? They are asking",
    "What caused you to do what you did What": "What caused you to do what you did? What",
}


def found(text):
    """Where each question ends: [(start, end, how its end was known, how it opens)]."""
    out, last = [], 0
    for m in sorted([*OPENS.finditer(text), *LOWER.finditer(text)], key=lambda m: m.start()):
        at = m.start()
        if at < last:
            continue
        bare = re.sub(r"^(?:And|Then|So|But|Or|Nay|Yes|Now|Nor|Indeed|Verily|O [^,]*?),? (?=[A-Z])", "", m[0])
        line = text.rfind("\n", 0, at) + 1
        inside = text[at - 1:at] == " " and re.search(r"[A-Za-z`'ﷺ)] $", text[line:at])
        if NEVER.match(bare) or text.startswith("#", line) and at > line + 4 or inside and RELATIVE.match(bare) and out[-1:] and out[-1][1] != at - 1 or inside and RELATIVE.match(bare) and not out:
            continue
        if NEVER.match(text, at) or STATED.match(text, at) or text[at - 2:at] == ", " and RELATIVE.match(bare):
            continue
        i, end, how = m.end() - 1, None, None
        while True:
            stop = STOPS.search(text, i)
            if not stop:
                break
            for x in BEGINS.finditer(text, m.end() - 1, stop.start() + 1):
                before = text[max(at, x.start() - 30):x.start()]
                if text.count("(", at, x.start()) > text.count(")", at, x.start()) or RUNS_ON.search(before):
                    continue
                if HALF.search(before) and not CLOSED.match(text, x.end()):
                    continue
                end, how = x.start(), "soft"
                break
            if end is not None:
                break
            if stop[0] in "'’" and re.match(r". [a-z]", text[stop.start():stop.start() + 3]):
                i = stop.end()                                                   # "What does `kill' mean"
                continue
            if stop[0] == ")" and text.count("(", at, stop.start()) > text.count(")", at, stop.start()):
                i = stop.end()                                                   # a bracket inside the question
                continue
            end, how = stop.start(), stop[0]
            break
        if end is None or how in ".!;?" or text.startswith(NOT_ASKED, at):
            continue
        if how == "soft" and text[end - 1] in "'\"" and text.count(text[end - 1], at, end) % 2:
            end -= 1                                                             # "…of Allah' He said": before the mark
        if how == "\n" and text[end - 1] in "'\"" and text.count(text[end - 1], at, end) % 2:
            end -= 1
        while text[end - 1] == " ":
            end -= 1
        if how != "soft" and RUNS_ON.search(text[max(at, end - 30):end]) or how == "\n" and HALF.search(text[max(at, end - 30):end]):
            continue
        if text[end - 1] in ",:-(" or how == "\n" and (inside or text.startswith("#", line)) and not re.match(r"#+ $", text[line:at]):
            continue
        out.append((at, end, how, m[0]))
        last = end
    return out


def asked(text):
    for old, new in ASKED.items():
        text = text.replace(old, new)
    for _ in range(6):                                                           # a mark put in can show where the next question opens
        at, out = 0, []
        for _, end, _, _ in found(text):
            out += [text[at:end], "?"]
            at = end
        if not out:
            break
        text = "".join(out) + text[at:]
    return text

