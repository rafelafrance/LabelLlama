#!/usr/bin/env python3

r"""
Group OCR outputs into different views of the same label for MSA of text.

Pinned specimens take us into the 3rd dimension where the specimen itself can obscure
the labels from certain angles (or every angle). To help counteract this researchers
will take several images of a specimen from different angles (like 12, 3, 6, 9-o'clock)
to try and find the best angle to OCR the labels. Note that if there are multiple labels
for a specimen the best angles for labels may not be the same. I.e. one label be best
be viewed at 3-o'clock and another is best viewed at 7-o'clock, etc.

I am usually given a batch of images all jumbled together. So there are 6 images of
specimen 1, and then 6 images of specimen 2 and so on. The purpose of this script is to
add a column to the OCR output that identifies which images are for the same specimen.

Later in the pipeline I perform shenanigans on the grouped OCR output to find the best
OCR results for the labels. Right now it's a multiple sequence alignment (MSA) of the
OCR but that may change.

If `pattern` = r"(\w+\s\w+)\.*":
    - "this file 3 o'clock" -> this file
    - "this file 6 o'clock" -> this file
    - "that file 3 o'clock" -> that file
Keep whatever is in the parentheses and discard the rest.
"""

import argparse
import re
import textwrap
from collections import defaultdict
from pathlib import Path

import pandas as pd

from llama.pylib import log


def msa_ocr_results(args: argparse.Namespace) -> None:
    job_began = log.job_began(args.log_file, args=args)

    grouped = defaultdict(list)
    ocr_results = pd.read_csv(args.in_csv).fillna("").to_dict("records")

    pattern = re.compile(args.pattern)

    for row in ocr_results:
        key = Path(row["source"]).stem
        match = pattern.match(key)
        key = "".join(match.groups())
        grouped[key].append(row)

    output_rows = []
    for key, rows in grouped.items():
        for row in rows:
            row["specimen"] = key
            output_rows.append(row)

    df = pd.DataFrame(output_rows)
    df.to_csv(args.out_csv, index=False)

    log.job_elapsed(job_began)


def parse_args(args: list[str] | None = None) -> argparse.Namespace:
    arg_parser = argparse.ArgumentParser(
        allow_abbrev=True,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=textwrap.dedent(
            """Group OCR results of the same specimen.""",
        ),
    )
    arg_parser.add_argument(
        "--in-csv",
        type=Path,
        required=True,
        metavar="PATH",
        help="""These CSV files contain results from OCR runs. You may use globs.""",
    )
    arg_parser.add_argument(
        "--out-csv",
        type=Path,
        required=True,
        metavar="PATH",
        help="""Write the multiple sequence consensuses to this CSV file.""",
    )
    arg_parser.add_argument(
        "--pattern",
        required=True,
        metavar="PATTERN",
        help="""A regex pattern to group images belonging to a single specimen.
            This regex will remove characters from the file's stem to come up
            with a name to group the files under. Capturing groups [between parentheses]
            contain the text you want to keep."""
    )
    arg_parser.add_argument(
        "--log-file",
        type=Path,
        metavar="PATH",
        help="""Append logging notices to this file. It also logs the script arguments
            so you may use this to keep track of what you did.""",
    )
    arg_parser.add_argument(
        "--notes",
        metavar="STRING",
        help="""Notes for logging. They only appear in the log file.""",
    )
    ns = arg_parser.parse_args(args)
    return ns


if __name__ == "__main__":
    ARGS = parse_args()
    msa_ocr_results(ARGS)
