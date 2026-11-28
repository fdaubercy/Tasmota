"""Banc de fils_github.py, sans reseau (faux gh). Code de sortie 0 = vert.
Lancer : python .claude/hooks/test_fils_github.py
"""
import os
import sys
import threading

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fils_github as F

ISSUE = {"depot": "o/r", "type": "issues", "numero": 7}
DISC = {"depot": "o/r", "type": "discussions", "numero": 9}
echecs = 0


def verifie(nom, ok):
    global echecs
    print(("ok     " if ok else "ECHEC  ") + nom)
    echecs += 0 if ok else 1


def faux(coms_issue, fermee=False, disc=None):
    def appel(args):
        if args[0] == "repos/o/r/issues/7":
            return {"state": "closed" if fermee else "open"}
        if args[0].startswith("repos/o/r/issues/7/comments"):
            return [{"user": {"login": a}, "created_at": d, "body": "Thanks, **fixed** in\n> quote\n```c\nx\n```\n" + "y" * 300}
                    for a, d in coms_issue]
        if args[0] == "graphql":
            return disc
        return None
    return appel


def discussion(noeuds, closed=False, answer=None):
    return {"data": {"repository": {"discussion": {"closed": closed, "answer": answer, "comments": {"nodes": noeuds}}}}}


etat = {}
verifie("premier releve : memorise sans notifier",
        F.releve([ISSUE], etat, "moi", faux([("a", "2026-11-01T00:00:00Z")])) == [] and etat["fils"][F.url(ISSUE)]["vues"] == 1)
m = F.releve([ISSUE], etat, "moi", faux([("a", "2026-11-01"), ("moi", "2026-11-02"), ("b", "2026-11-03T10:00:00Z")]))
verifie("une nouvelle reponse d'un autre : signalee, auteur et date", len(m) == 1 and "1 nouvelle" in m[0][1] and "b le 2026-11-03" in m[0][1])
verifie("extrait : Markdown aplati, citation et code retires, 200 car. au plus",
        m[0][2].startswith("Thanks, fixed in [code] yyy") and len(m[0][2]) == 200 and m[0][2].endswith("…"))
verifie("ma propre reponse ne compte pas", etat["fils"][F.url(ISSUE)]["vues"] == 2)
verifie("rien de neuf : silence", F.releve([ISSUE], etat, "moi", faux([("a", "1"), ("moi", "2"), ("b", "3")])) == [])
m = F.releve([ISSUE], etat, "moi", faux([("a", "1"), ("b", "3")], fermee=True))
verifie("fil ferme : signale une fois", len(m) == 1 and "ferme" in m[0][1])
verifie("... pas deux fois", F.releve([ISSUE], etat, "moi", faux([("a", "1"), ("b", "3")], fermee=True)) == [])
verifie("releve en echec : etat garde, silence", F.releve([ISSUE], etat, "moi", lambda a: None) == [] and etat["fils"][F.url(ISSUE)]["vues"] == 2)

etat = {}
n1 = [{"author": {"login": "x"}, "createdAt": "2026-11-15T01:00:00Z", "replies": {"nodes": []}}]
F.releve([DISC], etat, "moi", faux([], disc=discussion(n1)))
n2 = [{"author": {"login": "x"}, "createdAt": "2026-11-15T01:00:00Z",
       "replies": {"nodes": [{"author": {"login": "y"}, "createdAt": "2026-11-16T02:00:00Z"},
                             {"author": {"login": "moi"}, "createdAt": "2026-11-16T03:00:00Z"}]}}]
m = F.releve([DISC], etat, "moi", faux([], disc=discussion(n2)))
verifie("discussion : reponse imbriquee d'un autre comptee, la mienne non", len(m) == 1 and "y le 2026-11-16" in m[0][1])
m = F.releve([DISC], etat, "moi", faux([], disc=discussion(n2, answer={"id": "A"})))
verifie("discussion : solution marquee signalee", len(m) == 1 and "solution" in m[0][1])
verifie("discussion illisible : None", F.reponses(DISC, "moi", lambda a: {"data": None}) is None)
# Pull request : relectures et remarques sur le code. Champs et etats releves sur de vraies PR publiques le 2026-11-28 ;
# chaque remarque sur une ligne y arrive avec une relecture COMMENTED au corps vide, qui ne doit pas compter en plus.
PR = {"depot": "o/r", "type": "issues", "numero": 12}


def relecture(auteur, etat_gh, corps="", date="2026-11-20T10:00:00Z"):
    return {"user": {"login": auteur}, "state": etat_gh, "body": corps, "submitted_at": date}


def remarque(auteur, corps, date="2026-11-20T10:00:00Z", chemin="tasmota/x.ino"):
    return {"user": {"login": auteur}, "body": corps, "path": chemin, "created_at": date}


def faux_pr(relectures=(), remarques=(), appels=None):
    def appel(args):
        if appels is not None:
            appels.append(args[0])
        if args[0] == "repos/o/r/issues/12":
            return {"state": "open", "pull_request": {"url": "u"}}
        if args[0].startswith("repos/o/r/issues/12/comments"):
            return []
        if args[0].startswith("repos/o/r/pulls/12/reviews"):
            return None if relectures is None else list(relectures)
        if args[0].startswith("repos/o/r/pulls/12/comments"):
            return None if remarques is None else list(remarques)
        return None
    return appel


etat = {}
verifie("PR : premier releve memorise", F.releve([PR], etat, "moi", faux_pr()) == [] and etat["fils"].get(F.url(PR), {}).get("vues") == 0)
r1 = [relecture("theo", "CHANGES_REQUESTED", "Please rename it", "2026-11-21T08:00:00Z")]
m = F.releve([PR], etat, "moi", faux_pr(r1))
verifie("PR : relecture avec changements demandes signalee", len(m) == 1 and "theo le 2026-11-21" in m[0][1]
        and "changements demandes" in m[0][1] and m[0][2] == "Please rename it")
r2 = r1 + [relecture("theo", "COMMENTED", "", "2026-11-22T08:00:00Z")]
c2 = [remarque("theo", "Why `delay`?", "2026-11-22T08:00:00Z", "tasmota/xdrv_58.ino")]
m = F.releve([PR], etat, "moi", faux_pr(r2, c2))
verifie("PR : remarque sur le code signalee UNE fois (enveloppe vide ignoree)", len(m) == 1
        and "1 nouvelle" in m[0][1] and "remarque sur le code" in m[0][1] and m[0][2] == "Why delay?")
verifie("PR : la ligne lue par Claude ne porte aucun texte libre venu de GitHub (chemin, corps)",
        len(m) == 1 and "xdrv_58" not in m[0][1] and "delay" not in m[0][1])
r3 = r2 + [relecture("theo", "APPROVED", "", "2026-11-23T08:00:00Z")]
m = F.releve([PR], etat, "moi", faux_pr(r3, c2))
verifie("PR : approbation sans texte signalee", len(m) == 1 and "approuvee" in m[0][1])
r4 = r3 + [relecture("theo", "PENDING", "brouillon", "2026-11-24T08:00:00Z"), relecture("moi", "COMMENTED", "ma reponse")]
verifie("PR : brouillon de relecture et ma relecture ignores",
        F.releve([PR], etat, "moi", faux_pr(r4, c2 + [remarque("moi", "done")])) == [])
verifie("PR : relectures illisibles : etat garde", F.releve([PR], etat, "moi", faux_pr(None, c2)) == []
        and etat["fils"][F.url(PR)]["vues"] == 3)
verifie("PR : remarques illisibles : None", F.reponses(PR, "moi", faux_pr(r3, None)) is None)
appels = []
F.reponses(ISSUE, "moi", lambda a: (appels.append(a[0]), faux([("a", "1")])(a))[1])
verifie("issue simple : aucun appel aux pulls/", len(appels) == 2 and not any("pulls/" in a for a in appels))

# Les fils sont releves en parallele (en file, 10 fils prenaient 30 s au demarrage) : chacun attend ici l'autre.
rendez_vous = threading.Barrier(2, timeout=3)
ensemble = []


def appel_qui_attend(args):
    if args[0] in ("repos/o/r/issues/7", "repos/o/r/issues/12"):
        try:
            rendez_vous.wait()
            ensemble.append(args[0])
        except threading.BrokenBarrierError:
            return None
    return faux_pr()(args) if "/12" in args[0] else faux([])(args)


etat = {}
F.releve([ISSUE, PR], etat, "moi", appel_qui_attend)
verifie("deux fils releves en meme temps", len(ensemble) == 2 and len(etat["fils"]) == 2)

verifie("URL acceptee", bool(F.RE_URL.match("https://github.com/arendst/Tasmota/discussions/25280")))
verifie("URL refusee (pull)", not F.RE_URL.match("https://github.com/arendst/Tasmota/pull/1"))

verifie("traduction sans programme claude : texte d'origine", F.traduis("Hello", programme=os.devnull + "_absent") == "Hello")
verifie("traduction d'un extrait vide : rien a faire", F.traduis("") == "")

print("TEST_FILS_GITHUB:", "OK" if echecs == 0 else f"ECHEC ({echecs})")
sys.exit(1 if echecs else 0)
