"""The Runlist API test framework for Robot Framework.

``runlist.RunlistLibrary`` is the library the suites import (through ``resources/runlist.resource``);
``runlist.modifiers.CaseTags`` derives tags from case IDs before the run.
"""

from .library import RunlistLibrary

__all__ = ["RunlistLibrary"]
