module issuesbrowser.prohelpcompat;

import std.stdio;
import std.string;
import std.file;
import std.path;
import std.algorithm;
import std.array;
import kdl;

/// ProHelp-compatible intercept for `?` / `--help` using the `help.kdl` schema.
/// Full FreeCLI/prohelp can replace this import when the toolchain builds it cleanly.
bool intercept(string[] args) {
	if (args.length < 2) return false;
	auto trigger = args[1].toLower;
	string[] bases = ["?", "help", "--help", "-h", "--?"];
	bool matched;
	string pathSpec;
	foreach (t; bases) {
		if (trigger == t) { matched = true; break; }
		if (trigger.startsWith(t ~ ":")) { matched = true; break; }
	}
	if (!matched) return false;

	if (args.length >= 3) pathSpec = args[2 .. $].join(" ");

	auto schema = loadHelpKdl();
	if (schema.length == 0) {
		writeln("issues-browser help (help.kdl not found)");
		writeln("  --sync --list --monitor-add --monitor-list --find-dbs --yes");
		return true;
	}
	renderHelp(schema, pathSpec);
	return true;
}

private string loadHelpKdl() {
	string[] candidates = [
		buildPath(getcwd(), "help.kdl"),
		absolutePath("help.kdl"),
	];
	try { candidates ~= buildPath(dirName(thisExePath()), "help.kdl"); } catch (Exception) {}
	foreach (c; candidates) {
		if (exists(c)) return readText(c);
	}
	return "";
}

private void renderHelp(string content, string pathSpec) {
	try {
		KdlDocument root = parseKdl(content);
		foreach (node; root.nodes) {
			if (node.name != "command") continue;
			string title, summary, description;
			foreach (c; node.children) {
				if (c.name == "title" && c.arguments.length) title = c.arguments[0].toString();
				else if (c.name == "summary" && c.arguments.length) summary = c.arguments[0].toString();
				else if (c.name == "description" && c.arguments.length) description = c.arguments[0].toString();
			}
			writeln(title.length ? title : "issues-browser");
			if (summary.length) writeln(summary);
			writeln();
			if (pathSpec.length == 0 && description.length) {
				writeln(description);
				writeln();
			}
			foreach (sec; node.children) {
				if (sec.name != "topic" && sec.name != "section") continue;
				string secName = sec.arguments.length ? sec.arguments[0].toString() : "";
				if (pathSpec.length && secName != pathSpec && !pathSpec.canFind(secName))
					continue;
				string secSummary, secContent;
				foreach (f; sec.children) {
					if (f.name == "summary" && f.arguments.length) secSummary = f.arguments[0].toString();
					else if (f.name == "content" && f.arguments.length) secContent = f.arguments[0].toString();
				}
				writeln("== ", secName, (secSummary.length ? " — " ~ secSummary : ""));
				if (secContent.length) writeln(secContent);
				foreach (ex; sec.children) {
					if (ex.name == "example" && ex.arguments.length >= 2)
						writeln("  # ", ex.arguments[0].toString(), "\n  ", ex.arguments[1].toString());
				}
				writeln();
			}
		}
	} catch (Exception e) {
		writeln("Failed to parse help.kdl: ", e.msg);
	}
}
