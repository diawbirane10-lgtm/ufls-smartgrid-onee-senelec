from __future__ import annotations

import csv
from pathlib import Path

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

ROOT = Path(__file__).resolve().parents[1]
REPORT_DIR = ROOT / "reports"
ASSET_DIR = REPORT_DIR / "assets"
RESULT_DIR = ROOT / "results"
PORTFOLIO_URL = "https://bdiaw.lovable.app/"


def load_summary() -> dict[str, dict[str, str]]:
    with (RESULT_DIR / "summary.csv").open(newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    return {row["case_id"]: row for row in rows}


def load_validation() -> list[dict[str, str]]:
    path = RESULT_DIR / "validation" / "validation_report.csv"
    if not path.exists():
        return []
    with path.open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def fnum(row: dict[str, str], key: str, digits: int = 1) -> str:
    return f"{float(row[key]):.{digits}f}"


def bool_word(value: str, lang: str) -> str:
    ok = str(value).strip().lower() in {"1", "true", "yes", "oui"}
    if lang == "fr":
        return "Oui" if ok else "Non"
    return "Yes" if ok else "No"


def add_page_number_field(paragraph) -> None:
    run = paragraph.add_run()
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = "PAGE"
    fld_end = OxmlElement("w:fldChar")
    fld_end.set(qn("w:fldCharType"), "end")
    run._r.append(fld_begin)
    run._r.append(instr)
    run._r.append(fld_end)


def add_footer(doc: Document) -> None:
    section = doc.sections[0]
    footer_p = section.footer.paragraphs[0]
    footer_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    add_page_number_field(footer_p)


def add_title(doc: Document, text: str) -> None:
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = par.add_run(text)
    run.bold = True
    run.font.name = "Times New Roman"
    run.font.size = Pt(16)


def add_centered(doc: Document, text: str, size: float = 10.5, bold: bool = False, link_style: bool = False) -> None:
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = par.add_run(text)
    run.bold = bold
    run.font.name = "Times New Roman"
    run.font.size = Pt(size)
    if link_style:
        run.font.color.rgb = RGBColor(0x11, 0x55, 0xCC)
        run.font.underline = True


def add_body(doc: Document, text: str, justify: bool = True) -> None:
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY if justify else WD_ALIGN_PARAGRAPH.LEFT
    par.paragraph_format.space_after = Pt(6)
    run = par.add_run(text)
    run.font.name = "Times New Roman"
    run.font.size = Pt(10.5)


def add_heading(doc: Document, text: str) -> None:
    par = doc.add_paragraph()
    par.paragraph_format.space_before = Pt(10)
    par.paragraph_format.space_after = Pt(4)
    run = par.add_run(text)
    run.bold = True
    run.font.name = "Times New Roman"
    run.font.size = Pt(12)


def add_caption(doc: Document, text: str) -> None:
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_after = Pt(10)
    run = par.add_run(text)
    run.italic = True
    run.font.name = "Times New Roman"
    run.font.size = Pt(9)


def add_image(doc: Document, path: Path, width_cm: float = 16.0) -> None:
    if not path.exists():
        add_body(doc, f"[Missing figure: {path.name}]", justify=False)
        return
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = par.add_run()
    run.add_picture(str(path), width=Cm(width_cm))


def add_result_table(doc: Document, summary: dict[str, dict[str, str]], lang: str) -> None:
    headers = (
        ["Cas", "Réseau", "f nadir", "t nadir", "Délestage max", "Délestage final", "Effondrement", "Restauré"]
        if lang == "fr"
        else ["Case", "Network", "f nadir", "t nadir", "Max shedding", "Final shedding", "Collapse", "Restored"]
    )
    table = doc.add_table(rows=1, cols=len(headers))
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, header in enumerate(headers):
        run = table.rows[0].cells[i].paragraphs[0].add_run(header)
        run.bold = True
        run.font.name = "Times New Roman"
        run.font.size = Pt(8.5)

    for case in ("ONEE", "SENELEC"):
        row = summary[case]
        values = [
            case,
            row["name"],
            f"{fnum(row, 'f_nadir_Hz', 3)} Hz",
            f"{fnum(row, 't_nadir_s', 2)} s",
            f"{fnum(row, 'max_shed_percent', 1)} %",
            f"{fnum(row, 'final_shed_percent', 1)} %",
            bool_word(row["collapse"], lang),
            bool_word(row["restored_by_end"], lang),
        ]
        cells = table.add_row().cells
        for i, value in enumerate(values):
            run = cells[i].paragraphs[0].add_run(value)
            run.font.name = "Times New Roman"
            run.font.size = Pt(8.5)


def add_parameter_table(doc: Document, lang: str) -> None:
    rows = [
        ["S_base", "11.0 GW", "1.4 GW"],
        ["P_load0", "6.5 GW", "700 MW"],
        ["H", "5.0 s", "3.0 s"],
        ["D", "1.5 pu/pu", "1.0 pu/pu"],
        ["R", "0.05 pu/pu", "0.05 pu/pu"],
        ["Tg", "6.0 s", "4.0 s"],
        ["P_gov_max", "0.15 pu", "0.12 pu"],
        ["P_loss", "1540 MW", "168 MW"],
        ["f_alert", "49.5 Hz", "49.5 Hz"],
        ["stage 1", "49.0 Hz / 10 %", "49.0 Hz / 12 %"],
        ["stage 2", "48.7 Hz / 15 %", "48.6 Hz / 18 %"],
        ["stage 3", "48.4 Hz / 20 %", "48.2 Hz / 25 %"],
        ["t_confirm", "0.30 s", "0.25 s"],
        ["f_restore", "49.90 Hz", "49.90 Hz"],
        ["t_restore_hold", "5.0 s", "6.0 s"],
        ["f_collapse", "47.5 Hz", "47.0 Hz"],
    ]
    headers = ["Paramètre", "ONEE", "SENELEC"] if lang == "fr" else ["Parameter", "ONEE", "SENELEC"]
    table = doc.add_table(rows=1, cols=3)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, header in enumerate(headers):
        run = table.rows[0].cells[i].paragraphs[0].add_run(header)
        run.bold = True
        run.font.name = "Times New Roman"
        run.font.size = Pt(9)
    for data_row in rows:
        cells = table.add_row().cells
        for i, value in enumerate(data_row):
            run = cells[i].paragraphs[0].add_run(value)
            run.font.name = "Times New Roman"
            run.font.size = Pt(9)


def add_validation_table(doc: Document, validation: list[dict[str, str]], lang: str) -> None:
    headers = ["Cas", "Contrôle", "Résultat", "Détail"] if lang == "fr" else ["Case", "Check", "Result", "Detail"]
    table = doc.add_table(rows=1, cols=4)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, header in enumerate(headers):
        run = table.rows[0].cells[i].paragraphs[0].add_run(header)
        run.bold = True
        run.font.name = "Times New Roman"
        run.font.size = Pt(8.5)

    for row in validation:
        cells = table.add_row().cells
        values = [row["Case"], row["Check"], "OK" if row["Pass"] in {"1", "true", "True"} else "NOK", row["Detail"]]
        for i, value in enumerate(values):
            run = cells[i].paragraphs[0].add_run(value)
            run.font.name = "Times New Roman"
            run.font.size = Pt(8)


TEXT = {
    "fr": {
        "title": "Modélisation et simulation d'un relais UFLS pour Smart Grid appliqué aux réseaux ONEE et SENELEC",
        "abstract": (
            "Résumé— Ce rapport présente un modèle système d'un relais de délestage fréquence-métrique "
            "(Under-Frequency Load Shedding, UFLS) appliqué à deux cas africains: le réseau interconnecté "
            "ONEE au Maroc et le réseau SENELEC au Sénégal. Le projet combine une dynamique fréquence-puissance "
            "agrégée, un gouverneur à statisme, une action secondaire AGC et un automate Stateflow à seuils "
            "temporisés. Les simulations montrent que le délestage est déclenché avant l'effondrement fréquentiel, "
            "puis retiré automatiquement lorsque la fréquence revient dans la zone de restauration."
        ),
        "keywords": "Mots-clés—Smart Grid, UFLS, délestage, fréquence, Stateflow, Simulink, stabilité transitoire.",
        "sections": {
            "intro": "I. Introduction",
            "model": "II. Architecture et modèle dynamique",
            "params": "III. Paramètres et scénarios",
            "impl": "IV. Implémentation MATLAB/Simulink/Stateflow",
            "results": "V. Résultats de simulation",
            "validation": "VI. Validation, normes et limites",
            "conclusion": "VII. Conclusion",
            "refs": "Références",
        },
        "paragraphs": {
            "intro": (
                "La baisse de fréquence après une perte de production est l'un des mécanismes les plus critiques pour "
                "la sûreté d'un réseau électrique. Lorsque la réserve primaire et l'amortissement naturel ne suffisent "
                "pas à rétablir l'équilibre production-consommation, un relais UFLS déleste une fraction de charge selon "
                "des seuils prédéfinis. L'objectif du projet est de construire un banc de simulation reproductible, "
                "capable de comparer deux réseaux équivalents et de visualiser le comportement de l'automate."
            ),
            "model1": (
                "Le réseau est représenté par une machine équivalente. La fréquence est calculée par une équation de "
                "swing agrégée, exprimée en grandeur relative autour de 50 Hz. La perturbation est une perte de "
                "production appliquée à t = 10 s. La puissance délestée est retranchée de la perturbation active, ce "
                "qui ferme la boucle entre l'automate UFLS et la dynamique réseau."
            ),
            "model2": (
                "Le gouverneur suit une loi à statisme avec constante de temps Tg. Le signal mécanique de réserve "
                "primaire est saturé par P_gov_max, et l'AGC intègre lentement l'écart de fréquence afin de ramener le "
                "système vers la consigne nominale. L'automate comporte six états: NORMAL, ALERT, SHED1, SHED2, SHED3 "
                "et RESTORE. Chaque seuil de délestage est validé après une temporisation de confirmation; la "
                "restauration exige une fréquence supérieure à f_restore pendant une durée minimale."
            ),
            "params": (
                "Les paramètres ci-dessous ne constituent pas des données officielles d'exploitation. Ils sont choisis "
                "comme hypothèses d'ingénierie plausibles pour obtenir des scénarios comparables, stables et lisibles "
                "dans un projet de démonstration."
            ),
            "impl": (
                "Le projet fournit deux voies de simulation. La première est une boucle MATLAB pure, utilisée pour "
                "lancer rapidement les cas, générer les courbes et produire les validations. La seconde génère de vrais "
                "modèles Simulink avec un chart Stateflow pour le relais, afin de visualiser les états et les "
                "transitions graphiquement. Les modèles générés sont sf_ufls_onee.slx et sf_ufls_senelec.slx."
            ),
            "results": (
                "Dans les deux cas, la fréquence descend sous le seuil d'alerte puis active un délestage de premier "
                "niveau. La réponse du gouverneur et l'action AGC stabilisent ensuite le système. Une fois la fréquence "
                "maintenue au-dessus du seuil de restauration, la charge délestée est progressivement rétablie et "
                "l'automate revient à l'état NORMAL."
            ),
            "analysis": (
                "Le cas ONEE subit une perte de 1540 MW sur une base de charge de 6500 MW; le maximum de délestage est "
                "de 10 %. Le cas SENELEC utilise une base plus faible et une inertie plus réduite, mais le réglage de "
                "seuils et le délestage de 12 % permettent également d'éviter le seuil d'effondrement. Le nadir reste "
                "proche de 49 Hz dans les deux scénarios."
            ),
            "validation": (
                "La validation automatique vérifie les signaux finis, l'absence d'effondrement, le déclenchement UFLS, "
                "le retour à l'état restauré, les bornes d'état et les limites du gouverneur. Les douze contrôles "
                "exécutés sur les deux cas sont réussis."
            ),
            "limits": (
                "Les limites principales sont le caractère agrégé du modèle, l'absence de topologie détaillée "
                "lignes-jeux de barres, et l'usage de paramètres calibrés pour la démonstration. Pour une étude "
                "industrielle, il faudrait intégrer les protections réelles, les contraintes de sélectivité, les "
                "modèles de charges dépendantes de la tension et des données opérateur validées."
            ),
            "conclusion": (
                "Le banc de simulation remplit son objectif: il montre une chaîne complète perte de production - chute "
                "de fréquence - décision Stateflow - délestage - restauration. La génération automatique des modèles "
                "Simulink/Stateflow facilite la visualisation pédagogique, tandis que les scripts MATLAB assurent une "
                "validation reproductible des résultats."
            ),
            "refs": (
                "[1] P. Kundur, Power System Stability and Control, McGraw-Hill, 1994.\n"
                "[2] IEEE Power System Relaying Committee, Underfrequency Load Shedding Protection, technical guidance.\n"
                "[3] MathWorks, Simulink and Stateflow documentation, R2024a.\n"
                "[4] Scripts du projet: main_simulation.m, build_stateflow.m, validate_project.m."
            ),
        },
        "captions": {
            "param_table": "Tableau I. Paramètres principaux des deux cas d'étude.",
            "simulink": "Figure 1. Modèle Simulink généré pour le cas ONEE, avec boucle fermée entre dynamique réseau et relais UFLS.",
            "stateflow": "Figure 2. Chart Stateflow réel du relais UFLS, exporté depuis sf_ufls_onee.slx.",
            "summary_table": "Tableau II. Synthèse des performances simulées.",
            "onee": "Figure 3. Résultats temporels du cas ONEE: fréquence, réserve primaire, puissance délestée et état de l'automate.",
            "senelec": "Figure 4. Résultats temporels du cas SENELEC: fréquence, réserve primaire, puissance délestée et état de l'automate.",
            "validation_table": "Tableau III. Contrôles automatiques de validation du projet.",
        },
    },
    "en": {
        "title": "Modeling and Simulation of a Smart-Grid UFLS Relay Applied to the ONEE and SENELEC Networks",
        "abstract": (
            "Abstract— This report presents a system-level model of an under-frequency load shedding (UFLS) relay "
            "applied to two African grid cases: the ONEE interconnected system in Morocco and the SENELEC system in "
            "Senegal. The project combines aggregated frequency-power dynamics, droop-based primary control, secondary "
            "AGC action, and a timed-threshold Stateflow automaton. The simulations show that load shedding is triggered "
            "before frequency collapse and is automatically removed once frequency returns to the restoration range."
        ),
        "keywords": "Keywords—Smart Grid, UFLS, load shedding, frequency, Stateflow, Simulink, transient stability.",
        "sections": {
            "intro": "I. Introduction",
            "model": "II. Architecture and Dynamic Model",
            "params": "III. Parameters and Scenarios",
            "impl": "IV. MATLAB/Simulink/Stateflow Implementation",
            "results": "V. Simulation Results",
            "validation": "VI. Validation, Standards and Limits",
            "conclusion": "VII. Conclusion",
            "refs": "References",
        },
        "paragraphs": {
            "intro": (
                "Frequency decline after a generation loss is one of the most critical mechanisms for power-system "
                "security. When primary reserve and natural damping are not sufficient to rebalance generation and load, "
                "an UFLS relay sheds a fraction of demand according to predefined thresholds. The aim of this project is "
                "to build a reproducible simulation bench able to compare two equivalent networks and visualize the "
                "automaton behavior."
            ),
            "model1": (
                "The grid is represented by an equivalent machine. Frequency is computed through an aggregated swing "
                "equation expressed in per-unit deviation around 50 Hz. The disturbance is a generation loss applied at "
                "t = 10 s. Shed load is subtracted from the active disturbance, which closes the loop between the UFLS "
                "automaton and the grid dynamics."
            ),
            "model2": (
                "The governor follows a droop law with time constant Tg. The primary reserve signal is limited by "
                "P_gov_max, while AGC slowly integrates the frequency error to drive the system back toward nominal "
                "frequency. The automaton has six states: NORMAL, ALERT, SHED1, SHED2, SHED3 and RESTORE. Each shedding "
                "threshold is validated after a confirmation delay; restoration requires frequency to remain above "
                "f_restore for a minimum hold time."
            ),
            "params": (
                "The parameters below are not official operator data. They are engineering assumptions selected to "
                "obtain comparable, stable and readable demonstration scenarios."
            ),
            "impl": (
                "The project provides two simulation paths. The first one is a pure MATLAB loop used to run cases "
                "quickly, generate plots and perform validation. The second one generates real Simulink models with a "
                "Stateflow chart for the relay, allowing graphical visualization of states and transitions. The generated "
                "models are sf_ufls_onee.slx and sf_ufls_senelec.slx."
            ),
            "results": (
                "In both cases, frequency drops below the alert threshold and activates first-stage shedding. The "
                "governor response and AGC action then stabilize the system. Once frequency remains above the restoration "
                "threshold, the shed load is restored and the automaton returns to NORMAL."
            ),
            "analysis": (
                "The ONEE case applies a 1540 MW loss on a 6500 MW load base; the maximum shedding level is 10 %. The "
                "SENELEC case has a smaller base and lower inertia, but the selected thresholds and 12 % shedding also "
                "avoid the collapse threshold. The nadir remains close to 49 Hz in both scenarios."
            ),
            "validation": (
                "Automatic validation checks finite signals, absence of collapse, UFLS triggering, return to restored "
                "state, state bounds and governor limits. The twelve checks executed over the two cases all pass."
            ),
            "limits": (
                "The main limitations are the aggregated nature of the model, the absence of a detailed bus-line grid "
                "topology, and the use of calibrated demonstration parameters. An industrial study would require real "
                "protection settings, selectivity constraints, voltage-dependent load models and validated operator data."
            ),
            "conclusion": (
                "The simulation bench meets its objective: it demonstrates a complete chain from generation loss to "
                "frequency drop, Stateflow decision, load shedding and restoration. Automatic Simulink/Stateflow model "
                "generation supports graphical teaching, while the MATLAB scripts provide reproducible validation."
            ),
            "refs": (
                "[1] P. Kundur, Power System Stability and Control, McGraw-Hill, 1994.\n"
                "[2] IEEE Power System Relaying Committee, Underfrequency Load Shedding Protection, technical guidance.\n"
                "[3] MathWorks, Simulink and Stateflow documentation, R2024a.\n"
                "[4] Project scripts: main_simulation.m, build_stateflow.m, validate_project.m."
            ),
        },
        "captions": {
            "param_table": "Table I. Main parameters of the two study cases.",
            "simulink": "Figure 1. Generated Simulink model for the ONEE case, with a closed loop between grid dynamics and UFLS relay.",
            "stateflow": "Figure 2. Real Stateflow chart of the UFLS relay, exported from sf_ufls_onee.slx.",
            "summary_table": "Table II. Summary of simulated performance.",
            "onee": "Figure 3. ONEE time-domain results: frequency, primary reserve, shed power and automaton state.",
            "senelec": "Figure 4. SENELEC time-domain results: frequency, primary reserve, shed power and automaton state.",
            "validation_table": "Table III. Automatic project validation checks.",
        },
    },
}


def build_docx(lang: str, summary: dict[str, dict[str, str]], validation: list[dict[str, str]]) -> Path:
    t = TEXT[lang]
    doc = Document()
    section = doc.sections[0]
    section.left_margin = Cm(2.0)
    section.right_margin = Cm(2.0)
    section.top_margin = Cm(1.8)
    section.bottom_margin = Cm(1.8)

    style = doc.styles["Normal"]
    style.font.name = "Times New Roman"
    style.font.size = Pt(10.5)

    add_footer(doc)
    add_title(doc, t["title"])
    add_centered(doc, "Birane Diaw", size=10.5)
    add_centered(doc, PORTFOLIO_URL, size=10.5, link_style=True)
    qr_path = Path(r"C:\Users\cired\OneDrive\Documents\Projet_Ferroviaire\reports\assets\portfolio_qr.png")
    if qr_path.exists():
        add_image(doc, qr_path, width_cm=2.5)

    add_body(doc, t["abstract"])
    add_body(doc, t["keywords"])

    sections = t["sections"]
    paragraphs = t["paragraphs"]
    captions = t["captions"]

    add_heading(doc, sections["intro"])
    add_body(doc, paragraphs["intro"])

    add_heading(doc, sections["model"])
    add_body(doc, paragraphs["model1"])
    add_body(doc, paragraphs["model2"])

    add_heading(doc, sections["params"])
    add_body(doc, paragraphs["params"])
    add_caption(doc, captions["param_table"])
    add_parameter_table(doc, lang)

    add_heading(doc, sections["impl"])
    add_body(doc, paragraphs["impl"])
    add_image(doc, ASSET_DIR / "simulink_onee.png", width_cm=16.5)
    add_caption(doc, captions["simulink"])
    add_image(doc, ASSET_DIR / "stateflow_onee.png", width_cm=16.5)
    add_caption(doc, captions["stateflow"])

    doc.add_page_break()
    add_heading(doc, sections["results"])
    add_body(doc, paragraphs["results"])
    add_caption(doc, captions["summary_table"])
    add_result_table(doc, summary, lang)
    doc.add_paragraph()
    add_body(doc, paragraphs["analysis"])
    add_image(doc, RESULT_DIR / "onee_ufls.png", width_cm=16.5)
    add_caption(doc, captions["onee"])
    add_image(doc, RESULT_DIR / "senelec_ufls.png", width_cm=16.5)
    add_caption(doc, captions["senelec"])

    add_heading(doc, sections["validation"])
    add_body(doc, paragraphs["validation"])
    add_body(doc, paragraphs["limits"])
    if validation:
        add_caption(doc, captions["validation_table"])
        add_validation_table(doc, validation, lang)

    add_heading(doc, sections["conclusion"])
    add_body(doc, paragraphs["conclusion"])

    add_heading(doc, sections["refs"])
    par = doc.add_paragraph()
    run = par.add_run(paragraphs["refs"])
    run.font.name = "Times New Roman"
    run.font.size = Pt(8.5)

    out = REPORT_DIR / ("rapport_projet_ufls_smartgrid_FR.docx" if lang == "fr" else "ufls_smartgrid_project_report_EN.docx")
    doc.save(str(out))
    return out


def main() -> None:
    summary = load_summary()
    validation = load_validation()
    fr = build_docx("fr", summary, validation)
    en = build_docx("en", summary, validation)
    print(fr)
    print(en)


if __name__ == "__main__":
    main()
