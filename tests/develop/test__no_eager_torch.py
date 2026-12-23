"""Importing the package or its MCP server must not load torch.

torch takes seconds to import. ``scitex serve`` gives each package a few
seconds and leaves its tools out for the whole session when it takes longer.
"""

from __future__ import annotations

import subprocess
import sys

import pytest

pytest.importorskip("torch")


@pytest.mark.parametrize(
    "module",
    [
        "scitex_resource",
        "scitex_resource._specs",
        "scitex_resource._utils",
        "scitex_resource._mcp.server",
    ],
)
def test_import_does_not_load_torch(module):
    # Arrange
    code = f"import sys, {module}; print('torch' in sys.modules)"
    # Act
    result = subprocess.run(
        [sys.executable, "-c", code], capture_output=True, text=True, check=True
    )
    # Assert
    assert result.stdout.strip() == "False"
