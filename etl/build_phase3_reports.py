import os
import json
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image, Preformatted, PageBreak

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "docs", "phase3_results")
CH = os.path.join(ROOT, "docs", "charts")
os.makedirs(CH, exist_ok=True)
rd = lambda t: pd.read_csv(os.path.join(RES, t + ".csv"))
IDX = json.load(open(os.path.join(RES, "indexing.json")))

NAVY, TEAL, ORANGE, GREY = "#0b3d5c", "#1f8a8a", "#e07b39", "#9aa7b0"
plt.rcParams.update({"font.size": 9, "axes.spines.top": False, "axes.spines.right": False, "axes.edgecolor": GREY})
lac = lambda v: v / 100000

# ---------- numbers (all from query results) ----------
kpi = rd("A1").iloc[0]
makes = rd("A3")
top3 = makes.head(3)["share_pct"].sum()
mil = rd("A10")
corolla = rd("A5")
cities = rd("A6")
a7 = rd("A7")
auto = rd("A8").iloc[0]
fuel = rd("A9")
body = rd("A11")
age = rd("A12")
prov = rd("O5")
mon = rd("A2")
models = rd("A4")
corolla_share = models[(models.make == "Toyota") & (models.model == "Corolla")]["listings"].iloc[0] / kpi.total_listings * 100
yoy = corolla[corolla.model_year.between(2010, 2022)]["change_vs_previous_year_pct"].mean()
mil_hi = mil.iloc[1]["median_price"]
mil_lo = mil.iloc[5]["median_price"]
placeholder = mil.iloc[0]["listings"]
unknown_body = body[body.body_type == "Unknown"]["listings"].iloc[0]
unk_year = age[age.model_year_bucket == "Unknown"]["listings"].iloc[0]

# ---------- charts ----------
def save(name):
    plt.tight_layout()
    plt.savefig(os.path.join(CH, name), dpi=170)
    plt.close()


m = makes.head(8).iloc[::-1]
plt.figure(figsize=(6.2, 3.2))
plt.barh(m["make"], m["share_pct"], color=NAVY)
for i, v in enumerate(m["share_pct"]):
    plt.text(v + 0.4, i, f"{v:.1f}%", va="center", fontsize=8)
plt.xlabel("Share of all listings (%)")
plt.title("Three makes hold about 82% of listings", loc="left", fontweight="bold")
save("c1_make_share.png")

plt.figure(figsize=(6.2, 3.2))
plt.bar(range(len(makes.head(8))), lac(makes.head(8)["median_price"]), color=TEAL)
plt.xticks(range(8), makes.head(8)["make"], rotation=30, ha="right")
plt.ylabel("Median asking price (lacs PKR)")
plt.title("Median asking price by make (top 8 by listings)", loc="left", fontweight="bold")
save("c2_make_median.png")

plt.figure(figsize=(6.2, 3.2))
plt.plot(corolla["model_year"], lac(corolla["median_price"]), color=NAVY, marker="o", ms=3)
plt.ylabel("Median asking price (lacs PKR)")
plt.xlabel("Model year")
plt.title("Toyota Corolla: newer model year, higher asking price", loc="left", fontweight="bold")
save("c3_corolla_year.png")

mm = mil[mil.mileage_band != "6 Unknown"]
labels = ["<100 km", "100-25k", "25-50k", "50-100k", "100-150k", "150k+"]
plt.figure(figsize=(6.2, 3.2))
plt.bar(labels, lac(mm["median_price"]), color=[GREY, NAVY, NAVY, NAVY, NAVY, NAVY])
plt.ylabel("Median asking price (lacs PKR)")
plt.xlabel("Mileage band (first bar is the likely placeholder band)")
plt.title("Asking price falls as mileage rises", loc="left", fontweight="bold")
save("c4_mileage.png")

pv = prov[(prov.province != "ALL PROVINCES") & (prov.transmission != "ALL TRANSMISSIONS")].pivot(index="province", columns="transmission", values="median_price")
pv = pv.rename(index={"Islamabad Capital Territory": "Islamabad", "Khyber Pakhtunkhwa": "KP"})
ax = (pv / 100000).plot(kind="bar", color=[NAVY, ORANGE], figsize=(6.2, 3.2), rot=0)
ax.set_ylabel("Median asking price (lacs PKR)")
ax.set_xlabel("")
plt.title("Automatic vs manual median asking price by province", loc="left", fontweight="bold")
ax.set_ylim(0, 46)
plt.legend(frameon=False, ncol=2, loc="upper center")
save("c5_transmission.png")

c = cities.head(12).sort_values("vs_national_median_pct")
plt.figure(figsize=(6.2, 3.6))
plt.barh(c["city_name"], c["vs_national_median_pct"], color=[TEAL if v >= 0 else ORANGE for v in c["vs_national_median_pct"]])
plt.axvline(0, color=GREY, lw=0.8)
plt.xlabel("Median asking price vs national median (%)")
plt.title("City median vs national median (12 biggest cities)", loc="left", fontweight="bold")
save("c6_city.png")

d = pd.read_csv(os.path.join(RES, "A2.csv"))
import psycopg2
conn = psycopg2.connect(dbname=os.getenv("PGDATABASE", "raftar_dw"), host=os.getenv("PGHOST", "localhost"), user=os.getenv("PGUSER", "postgres"), password=os.getenv("PGPASSWORD", ""))
daily = pd.read_sql("SELECT full_date, listings FROM project_reporting.vw_daily_trend WHERE full_date BETWEEN '2022-08-26' AND '2022-10-09' ORDER BY 1", conn)
conn.close()
plt.figure(figsize=(6.2, 3.0))
plt.plot(pd.to_datetime(daily["full_date"]), daily["listings"], color=NAVY)
plt.ylabel("Listings per day (by last-updated date)")
plt.title("Listings per day rise toward the extract date", loc="left", fontweight="bold")
plt.xticks(rotation=30)
save("c7_daily.png")

b, a = IDX["before"], IDX["after"]
tags = list(b.keys())
plt.figure(figsize=(6.4, 3.2))
w = 0.38
plt.bar([i - w / 2 for i in range(len(tags))], [b[t]["exec_ms"] for t in tags], w, color=ORANGE, label="Before indexes")
plt.bar([i + w / 2 for i in range(len(tags))], [a[t]["exec_ms"] for t in tags], w, color=TEAL, label="After indexes")
plt.xticks(range(len(tags)), tags)
plt.yscale("log")
plt.ylabel("Execution time (ms, log scale)")
plt.title("EXPLAIN ANALYZE execution time", loc="left", fontweight="bold")
plt.legend(frameon=False)
save("c8_indexing.png")

# ---------- pdf helpers ----------
ss = getSampleStyleSheet()
H1 = ParagraphStyle("H1", parent=ss["Heading1"], fontSize=17, textColor=colors.HexColor(NAVY), spaceAfter=4)
H2 = ParagraphStyle("H2", parent=ss["Heading2"], fontSize=12, textColor=colors.HexColor(NAVY), spaceBefore=10, spaceAfter=4, keepWithNext=1)
B = ParagraphStyle("B", parent=ss["BodyText"], fontSize=9, leading=12.5)
SM = ParagraphStyle("SM", parent=B, fontSize=8, leading=10)
HD = ParagraphStyle("HD", parent=SM, textColor=colors.white, fontName="Helvetica-Bold")
BOX = ParagraphStyle("BOX", parent=B, backColor=colors.HexColor("#eef5f8"), borderPadding=6, spaceBefore=4, spaceAfter=8)
CODE = ParagraphStyle("CODE", fontName="Courier", fontSize=6.6, leading=8)
TEAM = "Team: Rafia Mohsin (24L-2595) | Khushbakht Sohail (24L-2604) | Ayesha Farooqui (24L-2520)"


def table(rows, widths):
    data = [[Paragraph(str(c), HD if i == 0 else SM) for c in r] for i, r in enumerate(rows)]
    t = Table(data, colWidths=[x * cm for x in widths], repeatRows=1)
    st = [("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b8c4cc")), ("VALIGN", (0, 0), (-1, -1), "TOP"),
          ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor(NAVY))]
    for i in range(2, len(rows), 2):
        st.append(("BACKGROUND", (0, i), (-1, i), colors.HexColor("#f1f5f8")))
    t.setStyle(TableStyle(st))
    return t


def footer(cv, doc):
    cv.saveState()
    cv.setFont("Helvetica", 7.5)
    cv.setFillColor(colors.grey)
    cv.drawString(1.8 * cm, 1.1 * cm, "RAFTAR | DL3004 DWBI Final Project | Phase 3")
    cv.drawRightString(A4[0] - 1.8 * cm, 1.1 * cm, f"Page {doc.page}")
    cv.restoreState()


def build(name, story):
    SimpleDocTemplate(os.path.join(ROOT, "reports", name), pagesize=A4, leftMargin=1.8 * cm, rightMargin=1.8 * cm,
                      topMargin=1.6 * cm, bottomMargin=1.8 * cm).build(story, onFirstPage=footer, onLaterPages=footer)


img = lambda n, w=13.5: Image(os.path.join(CH, n), width=w * cm, height=w * cm * (3.2 / 6.2) if n != "c6_city.png" else w * cm * (3.6 / 6.2))
P = lambda t, s=B: Paragraph(t, s)
fmt = lambda v: f"{v:,.0f}"

# ---------- Indexing report ----------
r = [P("RAFTAR | Phase 3 Indexing Report", H1), P("DL3004 | DWBI Final Project | Query Optimization with EXPLAIN ANALYZE and CREATE INDEX", B), P(TEAM, SM), Spacer(1, 6)]
r.append(P("1. Objective and method", H2))
r.append(P(
    f"Six representative warehouse queries (sql/11_benchmark_queries.sql) were measured with <b>EXPLAIN (ANALYZE, BUFFERS)</b> on the real warehouse "
    f"(fact table 88,549 rows, {IDX['fact_size']}). Step 1: all non-key indexes dropped and statistics refreshed with ANALYZE, then each query run {IDX['runs']} times after one warm-up run "
    "(the median execution time is reported). Step 2: <b>CREATE INDEX</b> statements (sql/10_indexes.sql) were applied, ANALYZE re-run, and the same measurement repeated. "
    "Data, server and settings were identical for both runs. Cost is the planner's estimated total cost of the top plan node.", B))
r.append(P("2. Indexes created", H2))
why = {
    "idx_fact_vehicle_key": ("fact_listing_observation (vehicle_key)", "foreign key used in every vehicle join (PostgreSQL does not index FKs automatically)"),
    "idx_fact_city_key": ("fact_listing_observation (city_key)", "foreign key used in every city join"),
    "idx_fact_last_updated_date_key": ("fact_listing_observation (last_updated_date_key)", "date range filters and joins to dim_date"),
    "idx_fact_asking_price": ("fact_listing_observation (asking_price_pkr)", "price range filters and ORDER BY price"),
    "idx_dim_vehicle_make_model_year": ("dim_vehicle (make, model, model_year)", "composite index for the make > model > year hierarchy filters"),
    "idx_dim_city_name": ("dim_city (city_name)", "filter by city name"),
}
rows = [["Index", "Table (columns)", "Size", "Why"]]
for n_, sz in IDX["index_sizes"]:
    rows.append([n_, why[n_][0], sz, why[n_][1]])
r.append(table(rows, [4.6, 4.6, 1.5, 6.5]))
r.append(P("3. Results: before vs after", H2))
rows = [["Query", "What it does", "Before ms", "After ms", "Faster by", "Cost before", "Cost after", "Plan change"]]
for t in b:
    bb, aa = b[t], a[t]
    ratio = bb["exec_ms"] / aa["exec_ms"]
    chg = f"{ratio:.1f}x" if ratio >= 1.15 else "no change"
    bn = [x for x in bb["nodes"] if "Scan" in x]
    an = [x for x in aa["nodes"] if "Scan" in x]
    pc = "Seq Scan to " + ", ".join(sorted({x.split(" on ")[0] for x in an if "Index" in x or "Bitmap" in x})) if any(("Index" in x or "Bitmap" in x) for x in an) else "same plan (Seq Scan)"
    rows.append([t, bb["title"][3:], f"{bb['exec_ms']:.2f}", f"{aa['exec_ms']:.2f}", chg, fmt(bb["cost"]), fmt(aa["cost"]), pc])
r.append(table(rows, [1.1, 4.4, 1.5, 1.4, 1.5, 1.5, 1.4, 4.6]))
r.append(Spacer(1, 6))
r.append(img("c8_indexing.png", 12.5))
r.append(P("4. Plan evidence (B3: date range, before and after)", H2))
r.append(P("<b>Before</b>: the planner reads all 88,549 fact rows and throws away 80,468 of them.", B))
r.append(Preformatted("\n".join(b["B3"]["plan_text"].split("\n")[:8]), CODE))
r.append(P("<b>After</b>: an Index Only Scan reads only the 8,081 matching entries; no table pages are fetched.", B))
r.append(Preformatted("\n".join(a["B3"]["plan_text"].split("\n")[:8]), CODE))
r.append(P("5. Plan evidence (B5: rare model lookup)", H2))
r.append(P("<b>Before</b> (top of plan)", B))
r.append(Preformatted("\n".join(b["B5"]["plan_text"].split("\n")[:7]), CODE))
r.append(P("<b>After</b> (top of plan)", B))
r.append(Preformatted("\n".join(a["B5"]["plan_text"].split("\n")[:7]), CODE))
r.append(P("6. Findings", H2))
for t in [
    "Selective queries gain the most: B4 (a narrow price range with LIMIT) and B5 (one make, model and year) drop from several milliseconds to well under a tenth of a millisecond, and the estimated cost falls by 85% to 98%.",
    "Medium-selectivity queries (B1 to B3) still gain 3x to 5x because the planner switches from scanning the full fact table to index scans or index-only scans on the foreign key and date columns.",
    "B6 reads every fact row to compute an average per make, so no index can help. The plan and cost stay the same and the small time difference is measurement noise. This is the expected result and shows that indexes are not a cure for full-table aggregations.",
    f"Trade-off: the six indexes take about 4.3 MB against a 7.3 MB fact table, and they add small costs to every INSERT in the ETL load. For a read-heavy analytics warehouse that is acceptable; for bulk loads the indexes can be created after loading, which is the order used here.",
    "Absolute times are small because the warehouse is only 88,549 rows. The relative gain and the changed plan shapes are the evidence, and they grow with data size. Times vary by a few tenths of a millisecond between runs; costs are deterministic.",
]:
    r.append(P("&bull; " + t))
r.append(P("7. How to reproduce", H2))
r.append(P("Run <font face='Courier'>python etl/run_phase3.py</font>. It drops the indexes, measures, creates the indexes, measures again, and writes docs/phase3_results/indexing.json. "
           "In pgAdmin you can run any query from sql/11_benchmark_queries.sql with <font face='Courier'>EXPLAIN (ANALYZE, BUFFERS)</font> in front of it, once after sql/10_drop_indexes.sql and once after sql/10_indexes.sql.", B))
build("Raftar_Phase3_Indexing_Report.pdf", r)

# ---------- Business insights report ----------
ci = []
ci.append(P("RAFTAR | Phase 3 Business Insights Report", H1))
ci.append(P("DL3004 | DWBI Final Project | Decision support from the used-car asking-price warehouse", B))
ci.append(P(TEAM, SM))
ci.append(Spacer(1, 6))
ci.append(P("1. Executive summary", H2))
ci.append(P(
    f"The warehouse holds {fmt(kpi.total_listings)} real PakWheels listings (Oct 2022 extract) across {kpi.makes} makes, {kpi.models} models and {kpi.cities} cities. "
    f"The median asking price is PKR {lac(kpi.median_asking_price):.1f} lacs (average {lac(kpi.avg_asking_price):.1f} lacs). "
    "All figures are advertised asking prices, not sale prices, and not revenue.", B))
ci.append(table([
    ["Headline finding", "Evidence"],
    ["Listings are concentrated in three makes", f"Toyota, Suzuki and Honda are {top3:.1f}% of listings; Toyota Corolla alone is {corolla_share:.1f}%"],
    ["Automatic cars are listed higher like-for-like", f"{auto.avg_auto_premium_pct}% average premium in {int(auto.comparable_groups)} same make-model-year groups; automatic is higher in {int(auto.groups_auto_higher)} of them"],
    ["Mileage drives price", f"median {lac(mil_hi):.1f} lacs at 100 to 24,999 km vs {lac(mil_lo):.1f} lacs at 150,000+ km ({(mil_lo / mil_hi - 1) * 100:.0f}%)"],
    ["Newer model year means higher price", f"Corolla median rises from {lac(corolla.iloc[10]['median_price']):.1f} lacs (2010) to {lac(corolla.iloc[22]['median_price']):.1f} lacs (2022), about {yoy:.0f}% per year on average"],
    ["City gaps shrink for the same model", "overall city medians differ by up to about 30% from the national median, but Corolla 2014 to 2018 medians in big cities sit within about 20% of each other"],
    ["Listing data has gaps worth fixing", f"{fmt(placeholder)} listings show under 100 km (likely placeholders), {fmt(unknown_body)} have no body type, {fmt(unk_year)} no model year"],
], [5.5, 11.7]))

ci.append(P("2. Market structure", H2))
ci.append(img("c1_make_share.png", 11.5))
ci.append(P(f"Suzuki is the budget leader (median {lac(makes.iloc[1]['median_price']):.1f} lacs), Honda sits in the middle ({lac(makes.iloc[2]['median_price']):.1f} lacs) and Toyota is higher ({lac(makes.iloc[0]['median_price']):.1f} lacs). "
            f"KIA, Hyundai and MG are small by volume but have the highest medians among the top makes (51 to 64 lacs). Body type tells the same story: sedan {body.iloc[0]['share_pct']:.1f}% and hatchback {body.iloc[1]['share_pct']:.1f}% of listings, SUV only "
            f"{body[body.body_type == 'SUV']['share_pct'].iloc[0]:.1f}% but with a median of {lac(body[body.body_type == 'SUV']['median_price'].iloc[0]):.0f} lacs. Petrol is {fuel[fuel.fuel_type == 'Petrol']['share_pct'].iloc[0]:.1f}% of listings; "
            f"hybrids ({fuel[fuel.fuel_type == 'Hybrid']['share_pct'].iloc[0]:.1f}%) have a median of {lac(fuel[fuel.fuel_type == 'Hybrid']['median_price'].iloc[0]):.0f} lacs against {lac(fuel[fuel.fuel_type == 'Petrol']['median_price'].iloc[0]):.1f} for petrol.", B))
ci.append(P("<b>So what:</b> volume is in a few mainstream models, so pricing guidance and inventory decisions there affect most of the market.", BOX))

ci.append(P("3. What moves the asking price", H2))
ci.append(img("c3_corolla_year.png", 11.5))
ci.append(img("c4_mileage.png", 11.5))
ci.append(img("c5_transmission.png", 11.5))
ci.append(P(f"The transmission chart compares all cars, so it mixes models and overstates the gap. The like-for-like check inside the same make, model and year is the fair one: automatic is {auto.avg_auto_premium_pct}% higher on average across {int(auto.comparable_groups)} groups (each side has at least 5 listings). "
            "The under-100 km band is shown in grey because values like 1 km are probably placeholders.", B))
ci.append(P("<b>So what:</b> age, mileage and transmission are the main price signals a buyer or seller should check before comparing two ads.", BOX))

ci.append(P("4. Geography", H2))
ci.append(img("c6_city.png", 11.5))
ci.append(P(f"Lahore ({cities.iloc[0]['vs_national_median_pct']:+.0f}%) and Islamabad ({cities.iloc[2]['vs_national_median_pct']:+.0f}%) list above the national median; Rawalpindi ({cities.iloc[3]['vs_national_median_pct']:+.0f}%) and Abbottabad list below, and smaller cities such as Mardan and Wah Cantt are lower still (-26% and -29%). "
            f"This is largely a mix effect (cheaper cars are listed in those cities). For Toyota Corolla 2014 to 2018 the gap is smaller: Rawalpindi {lac(a7[a7.city_name == 'Rawalpindi']['median_price'].iloc[0]):.1f} lacs, Karachi {lac(a7[a7.city_name == 'Karachi']['median_price'].iloc[0]):.1f}, "
            f"Lahore {lac(a7[a7.city_name == 'Lahore']['median_price'].iloc[0]):.1f}, Islamabad {lac(a7[a7.city_name == 'Islamabad']['median_price'].iloc[0]):.1f}, Peshawar {lac(a7[a7.city_name == 'Peshawar']['median_price'].iloc[0]):.1f}.", B))
ci.append(P("<b>So what:</b> compare the same model across cities, not raw city averages.", BOX))

ci.append(P("5. Time trend: read with care", H2))
ci.append(img("c7_daily.png", 11.5))
ci.append(P(
    "The date field is <b>ad last updated</b>, not the date a car was listed. Only about 1% of listings carry a date before 27 Aug 2022, and listings per day climb from about 1,100 at the end of August to roughly 3,000 to 4,800 in October. "
    "That shape comes from how recently ads were refreshed before the scrape, so it must <b>not</b> be read as market growth. "
    f"Monthly medians (Aug {lac(mon.iloc[0]['median_price']):.1f}, Sep {lac(mon.iloc[1]['median_price']):.1f}, Oct {lac(mon.iloc[2]['median_price']):.1f} lacs) are shown in the dashboard with the number of days covered (17, 30 and 10) and are not used for any decision below.", B))

ci.append(P("6. Decisions for management", H2))
ci.append(P("<b>Question:</b> based on the dashboard, what should management of a used-car marketplace or dealer network do?", B))
ci.append(table([
    ["#", "Decision", "Because (from the warehouse)", "Check before acting"],
    ["1", "Focus inventory sourcing and promotion on Toyota Corolla, Honda Civic and City, and Suzuki Cultus and Alto", f"Top 3 makes are {top3:.1f}% of listings; Corolla is {corolla_share:.1f}% alone; these models have the deepest comparable listing counts", "Listing share is advertised supply, not demand or sales"],
    ["2", "Prioritize automatic cars from model years 2015 to 2019", f"{age[age.model_year_bucket == '2015 - 2019']['share_pct'].iloc[0]:.1f}% of listings; automatic carries a {auto.avg_auto_premium_pct}% like-for-like asking premium", "Premium is on asking prices; confirm with transaction data"],
    ["3", "Build price guidance on same make, model, year and mileage band, not on city averages", "City gaps shrink for the same model; mileage band changes the median by more than half", "Use only groups with enough listings (10+)"],
    ["4", "Make mileage and body type mandatory when an ad is created", f"{fmt(placeholder)} listings (about {placeholder / kpi.total_listings * 100:.1f}%) show under 100 km and {fmt(unknown_body)} ({unknown_body / kpi.total_listings * 100:.1f}%) have no body type, which weakens every comparison", "Quick win; measure the gap again after the change"],
], [0.7, 5.2, 6.8, 4.5]))
ci.append(P("7. Limitations", H2))
for t in [
    "Single extract of asking prices from one site; no transaction prices, no demand data, no seller or buyer details.",
    "Dates are last-updated dates (almost all Aug to Oct 2022), so no real trend or seasonality can be claimed. CPI is not part of this warehouse, so Q10 is not answered.",
    "Make and model come from titles, so some variants fall under the model name. Electric is inferred from a kWh value.",
    "Medians use only listings that pass the Phase 2 cleaning rules (88,549 of 89,956 rows).",
]:
    ci.append(P("&bull; " + t))
build("Raftar_Phase3_Business_Insights_Report.pdf", ci)
print("phase 3 reports built")
