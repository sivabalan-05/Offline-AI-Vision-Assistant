"""Prompts used for each assistant mode.

The same prompts are used for the base model and, later, the fine-tuned model,
so the before/after comparison in the report is fair.
"""

MODES = ("currency", "medicine", "bus", "text", "scene")

MODE_PROMPTS = {
    "currency": (
        "This photo was taken by a blind person in India. "
        "Which Indian rupee note or coin is shown? "
        "Answer with only the value, for example: 500 rupees. "
        "If you cannot see a note or coin clearly, answer: not sure."
    ),
    "medicine": (
        "This photo shows a medicine strip or box. "
        "Read the medicine name, the strength (in mg) and the expiry date, exactly as printed. "
        "Answer in this format: Name: ...; Strength: ...; Expiry: ... "
        "Write 'not visible' for anything you cannot read."
    ),
    "bus": (
        "This photo shows a bus in India. "
        "What is the bus route number and the destination shown on the board? "
        "Answer in this format: Route: ...; Destination: ... "
        "Write 'not visible' for anything you cannot read."
    ),
    "text": (
        "Read all the text in this image exactly as written. "
        "The text may be in Tamil or English. "
        "If there is no readable text, answer: no text."
    ),
    "scene": (
        "Describe what is in front of the camera for a blind person in two short sentences. "
        "Mention any obstacle or danger first, with its direction (left, right or ahead)."
    ),
}


def prompt_for(mode: str, question: str = "") -> str:
    """Return the prompt for a mode. A custom question from the labels file wins."""
    if question and question.strip():
        return question.strip()
    if mode not in MODE_PROMPTS:
        raise ValueError(f"Unknown mode '{mode}'. Expected one of: {', '.join(MODES)}")
    return MODE_PROMPTS[mode]
