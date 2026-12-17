extends BasePanel
## Ekonomi [E]: bütçe (gelir/gider dökümü, vergi), piyasa (al-sat), politika ve kredi,
## şehir karşılaştırma tablosu.


func _ready() -> void:
	_setup("Ekonomi", "r_gold", 920, 600, ["Bütçe", "Piyasa", "Politika & Kredi", "Şehirler"])
	FinanceManager.changed.connect(func() -> void:
		if visible:
			_refresh())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	var t: Dictionary = EconomyManager.faction_totals(p)
	return "%d|%d|%d|%s|%d|%s" % [GameManager.total_months(), roundi(t["gold"] / 10.0), roundi(t["industry"] / 10.0),
		FinanceManager.get_policy(p), roundi(FinanceManager.debt.get(p, 0.0)), str(EconomyManager.tax_levels.get(p, 1))]


func _build(b: VBoxContainer) -> void:
	match _tab:
		0: _budget(b)
		1: _market(b)
		2: _policy(b)
		3: _cities(b)


func _budget(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var totals: Dictionary = EconomyManager.faction_totals(p)
	var rates: Dictionary = EconomyManager.faction_rates(p)
	var g: GridContainer = UIKit.grid(b, 4)
	for res: String in EconomyManager.RESOURCES:
		UIKit.stat(g, "r_" + res, EconomyManager.RESOURCE_NAMES[res].to_upper(), "%s  (%+.1f)" % [UIKit.fmt(totals[res]), rates[res]],
			UIKit.RES_COLORS[res] if rates[res] >= 0.0 else UIKit.BAD)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var inc: Dictionary = FinanceManager.income(p)
	var exd: Dictionary = FinanceManager.expenses(p)
	var gross: float = FinanceManager.gross_income(p)
	var spend: float = FinanceManager.total_expense(p)
	var top: float = maxf(1.0, maxf(gross, spend))
	var ic: VBoxContainer = UIKit.card(row, "Gelir (altın/ay)", UIKit.GOOD, "r_gold")
	ic.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var names: Dictionary = { "tax": "Vergi", "production": "Pazar ve üretim", "trade": "Ticaret rotaları", "arms": "Silah ihracatı" }
	for k: String in names:
		UIKit.bar_row(ic, names[k], inc[k] / top, UIKit.GOOD, ("+%.1f" % inc[k]) if inc[k] > 0.05 else "—")
	UIKit.kv(ic, "Toplam gelir", "+%.1f" % gross, UIKit.GOOD)
	var ec: VBoxContainer = UIKit.card(row, "Gider (altın/ay)", UIKit.BAD)
	ec.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var en: Dictionary = { "army": "Ordu bakımı", "navy": "Donanma bakımı", "air": "Hava kuvvetleri", "border": "Sınır birlikleri", "interest": "Kredi faizi", "city": "Şehir hizmetleri" }
	for k: String in en:
		UIKit.bar_row(ec, en[k], exd[k] / top, UIKit.BAD, ("−%.1f" % exd[k]) if exd[k] > 0.05 else "—")
	UIKit.kv(ec, "Toplam gider", "−%.1f" % spend, UIKit.BAD)
	var net: float = gross - spend
	var nc: VBoxContainer = UIKit.card(b, "Net bütçe", UIKit.GOOD if net >= 0.0 else UIKit.BAD)
	UIKit.label(nc, "%+.1f altın / ay" % net, 22, UIKit.GOOD if net >= 0.0 else UIKit.BAD)
	if net < 0.0:
		UIKit.hint(nc, "Bütçe açık veriyor. Hazine eksiye düşerse acil kredi çekilir; kredi limiti dolarsa iflas istikrarı düşürür. Çözüm: vergiyi artır, birlik terhis et, filoyu limana çek veya ticaret rotası kur.")
	# Vergi
	var tc: VBoxContainer = UIKit.card(b, "Vergi oranı", Color("fde047"))
	var names2: Array = []
	var tips: Array = []
	for t: Dictionary in EconomyManager.TAX_LEVELS:
		names2.append(t["name"])
		tips.append("Vergi ×%.1f, istikrar %+d" % [t["mult"], roundi(t["stability"])])
	UIKit.segmented(tc, names2, EconomyManager.tax_levels.get(p, 1), func(i: int) -> void:
		EconomyManager.set_tax_level(p, i)
		redraw(), tips)


func _market(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	UIKit.hint(b, "Fazla kaynağını altına çevir ya da eksiğini satın al. Her işlem fiyatı oynatır; fiyatlar zamanla taban değere döner. Serbest piyasa politikası alış-satış makasını daraltır.")
	var totals: Dictionary = EconomyManager.faction_totals(p)
	for res: String in ["food", "industry", "science"]:
		var c: VBoxContainer = UIKit.card(b, EconomyManager.RESOURCE_NAMES[res], UIKit.RES_COLORS[res], "r_" + res)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		c.add_child(h)
		var g: GridContainer = UIKit.grid(h, 4, 4)
		var price: float = FinanceManager.prices[res]
		var base: float = FinanceManager.BASE_PRICES[res]
		var trend: String = "▲" if price > base * 1.03 else ("▼" if price < base * 0.97 else "■")
		UIKit.stat(g, "", "PİYASA FİYATI", "%.2f %s" % [price, trend], UIKit.RES_COLORS[res], "Taban fiyat %.2f" % base)
		UIKit.stat(g, "r_gold", "ALIŞ (birim)", "%.2f" % FinanceManager.buy_price(p, res), UIKit.BAD)
		UIKit.stat(g, "r_gold", "SATIŞ (birim)", "%.2f" % FinanceManager.sell_price(p, res), UIKit.GOOD)
		UIKit.stat(g, "r_" + res, "STOĞUN", UIKit.fmt(totals[res]))
		var bh: HBoxContainer = HBoxContainer.new()
		bh.add_theme_constant_override("separation", 4)
		c.add_child(bh)
		for amt: int in [25, 100]:
			UIKit.button(bh, "Al %d  (−%d altın)" % [amt, ceili(FinanceManager.buy_price(p, res) * amt)], func() -> String:
				var e: String = FinanceManager.buy(p, res, amt)
				redraw()
				return e)
		for amt: int in [25, 100]:
			UIKit.button(bh, "Sat %d  (+%d altın)" % [amt, floori(FinanceManager.sell_price(p, res) * amt)], func() -> String:
				var e: String = FinanceManager.sell(p, res, amt)
				redraw()
				return e)


func _policy(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	UIKit.label(b, "EKONOMİ POLİTİKASI", 12, UIKit.DIM)
	var g: GridContainer = UIKit.grid(b, 2)
	var icons: Dictionary = { "mixed": "b_market", "free_market": "b_bank", "statist": "b_factory", "welfare": "b_hospital", "war_economy": "b_arms_factory" }
	for id: String in FinanceManager.POLICY_ORDER:
		var d: Dictionary = FinanceManager.POLICIES[id]
		var cur: bool = FinanceManager.get_policy(p) == id
		var t: Button = UIKit.tile(g, icons[id], ("✔ " if cur else "") + d["name"], d["desc"], "%s\n%s" % [d["name"], d["desc"]],
			func() -> String: return "" if not cur else "Uygulanıyor",
			func() -> String: return FinanceManager.set_policy(p, id), _tiles, redraw)
		t.custom_minimum_size.y = 64
		if cur:
			(_tiles[-1]["reason"] as Label).add_theme_color_override("font_color", UIKit.GOOD)
			t.add_theme_stylebox_override("normal", UITheme.box(Color("173a2a"), 7, UIKit.GOOD, 1))
			t.add_theme_stylebox_override("disabled", UITheme.box(Color("173a2a"), 7, UIKit.GOOD, 1))
	var since: int = GameManager.total_months() - int(FinanceManager.policy_month.get(p, -999))
	if since < FinanceManager.POLICY_COOLDOWN:
		UIKit.hint(b, "Politika %d ay sonra yeniden değiştirilebilir." % (FinanceManager.POLICY_COOLDOWN - since))
	# Kredi
	var lc: VBoxContainer = UIKit.card(b, "Kredi ve borç", Color("a78bfa"), "b_bank")
	var debt: float = FinanceManager.debt.get(p, 0.0)
	var lim: float = FinanceManager.max_debt(p)
	var kg: GridContainer = UIKit.grid(lc, 3)
	UIKit.stat(kg, "r_gold", "BORÇ", UIKit.fmt(debt), UIKit.BAD if debt > 0.0 else UIKit.DIM)
	UIKit.stat(kg, "", "AYLIK FAİZ", ("−%.1f" % FinanceManager.interest(p)) if debt > 0.0 else "—", UIKit.BAD,
		"Faiz oranı aylık %%%.1f%s" % [FinanceManager.LOAN_RATE * 100.0 * maxf(0.2, 1.0 + TechManager.bonus(p, "interest_mult")),
		" (Merkez Bankacılığı ile indirimli)" if TechManager.has(p, "central_banking") else ""])
	UIKit.stat(kg, "", "KREDİ LİMİTİ", UIKit.fmt(lim), Color("a78bfa"), "Aylık brüt gelirin 20 katı")
	UIKit.bar_row(lc, "Kullanım", debt / maxf(1.0, lim), UIKit.WARN, "%d%%" % roundi(debt / maxf(1.0, lim) * 100.0))
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 4)
	lc.add_child(bh)
	for amt: int in FinanceManager.LOAN_STEPS:
		UIKit.button(bh, "Kredi al +%d" % amt, func() -> String:
			var e: String = FinanceManager.take_loan(p, amt)
			redraw()
			return e)
	UIKit.button(bh, "Öde 100", func() -> String:
		var e: String = FinanceManager.repay(p, 100.0)
		redraw()
		return e)
	UIKit.button(bh, "Tümünü öde", func() -> String:
		var e: String = FinanceManager.repay(p, debt)
		redraw()
		return e)


func _cities(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var g: GridContainer = UIKit.grid(b, 8, 4)
	for h: String in ["Şehir", "Nüfus", "İstikrar", "Gıda", "Sanayi", "Altın", "Bilim", "Bina"]:
		UIKit.label(g, h, 12, UIKit.DIM)
	for cid: int in EconomyManager.cities_of(p):
		var c: Dictionary = EconomyManager.cities[cid]
		var r: Dictionary = EconomyManager.get_city_rates(cid)
		UIKit.label(g, c["name"] + ("  ★" if cid == DiplomacyManager.main_city(p) else ""), 14)
		UIKit.label(g, UIKit.fmt(c["pop"] / 1000.0) + "K", 13)
		var bar: ProgressBar = UIKit.bar(g, c["stability"] / 100.0, UIKit.GOOD if c["stability"] >= 45.0 else (UIKit.WARN if c["stability"] >= 25.0 else UIKit.BAD), "%d%%" % roundi(c["stability"]), 14)
		bar.custom_minimum_size.x = 90
		for res: String in EconomyManager.RESOURCES:
			UIKit.label(g, "%+.1f" % r[res], 13, UIKit.RES_COLORS[res] if r[res] >= 0.0 else UIKit.BAD)
		UIKit.label(g, "%d/%d" % [EconomyManager.building_count(c), EconomyManager.slots(c)], 13)
	UIKit.hint(b, "Başkentin altın değeri bütçe giderlerini (bakım, faiz) içerir.")
