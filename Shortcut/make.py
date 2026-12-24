"""Writes the shortcut «اشرح الشاشة»: a picture of the screen, onto the clipboard, and Turjuman opens and explains it.

It goes through the clipboard and an address of Turjuman's own, not through its Shortcuts actions: those are tied to
whoever signed the app, and this has to work whatever certificate it is signed with.
"""
import plistlib
import sys

SHOT = "6F0C1B7E-8E0B-4C52-9A3B-1D6A4C2E9F01"


def action(name, **p):
    return {"WFWorkflowActionIdentifier": f"is.workflow.actions.{name}", "WFWorkflowActionParameters": p}


shortcut = {
    "WFWorkflowClientVersion": "2605.0.5",
    "WFWorkflowMinimumClientVersion": 900,
    "WFWorkflowMinimumClientVersionString": "900",
    "WFWorkflowIcon": {"WFWorkflowIconStartColor": 431817727, "WFWorkflowIconGlyphNumber": 59786},
    "WFWorkflowImportQuestions": [],
    "WFWorkflowInputContentItemClasses": [],
    "WFWorkflowTypes": [],
    "WFWorkflowOutputContentItemClasses": [],
    "WFWorkflowHasOutputFallback": False,
    "WFWorkflowHasShortcutInputVariables": False,
    "WFWorkflowActions": [
        action("takescreenshot", UUID=SHOT),
        action("setclipboard", WFLocalOnly=True, WFInput={
            "Value": {"OutputName": "Screenshot", "OutputUUID": SHOT, "Type": "ActionOutput"},
            "WFSerializationType": "WFTextTokenAttachment",
        }),
        action("openurl", WFInput="turjuman://clipboard"),
    ],
}

with open(sys.argv[1], "wb") as f:
    plistlib.dump(shortcut, f, fmt=plistlib.FMT_BINARY)
