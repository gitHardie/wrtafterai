module("luci.controller.wrtafterai", package.seeall)

function index()
	entry({"admin", "wrtafterai"}, alias("admin", "wrtafterai", "about"), _("WrtAfterAI"), 90)
	entry({"admin", "wrtafterai", "about"}, template("wrtafterai/about"), _("About WrtAfterAI"), 10)
end
