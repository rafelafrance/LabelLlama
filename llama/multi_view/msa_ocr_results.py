#!/usr/bin/env python3

import argparse
import glob
import logging
import textwrap
from collections import defaultdict
from pathlib import Path

import pandas as pd
from tqdm import tqdm

from llama.msa.lib import char_sub_matrix, label_builder
from llama.msa.lib.align import LineAlign
from llama.pylib import log
from llama.results.model_status import ModelStatus


def msa_ocr_results(args: argparse.Namespace) -> None:
    job_began = log.job_began(args.log_file, args=args)

    rows = pd.read_csv(args.ocr_file).fillna("").to_dict("records")
    groups = defaultdict(list)

    for row in rows:
        groups[row["specimen"]].append(row)

    subs = char_sub_matrix.get()
    line = LineAlign(subs)
    records = []
    for specimen, views in tqdm(groups.items()):
        files = str([view["source"] for view in views])

        status = ModelStatus.ERROR
        if all(view["status"] == ModelStatus.SUCCESS for view in views):
            status = ModelStatus.SUCCESS

        texts = [view["text"] for view in views]
        aligned = line.align(texts)
        consensus = label_builder.find_consensus(aligned)

        alignment = "\n".join([" ".join(a.split()) for a in aligned])
        print()
        print(alignment)
        print()

        record = {
            "status": status,
            "source": specimen,
            "text": consensus,
            "alignment": alignment,
            "files": files,
        }
        records.append(record)

    df = pd.DataFrame(records)
    df.to_csv(args.consensus_file, index=False)

    log.job_elapsed(job_began)


def get_ocr_files(ocr_file: Path) -> dict[Path, None]:
    # Normalize the list of OCR files
    ocr_files: dict[Path, None] = {}
    for ocr_glob in ocr_file:
        matches = sorted(glob.glob(str(ocr_glob), recursive=True))

        if not matches:
            msg = f"No OCR files match the pattern: {ocr_glob}"
            logging.error(msg)
            raise SystemExit(1)

        for match in matches:
            path = Path(match).resolve()
            if not path.is_file():
                logging.warning("Not an OCR file, skipped: %s", path)
                continue
            ocr_files[path] = None


def parse_args(args: list[str] | None = None) -> argparse.Namespace:
    arg_parser = argparse.ArgumentParser(
        allow_abbrev=True,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=textwrap.dedent(
            """
            Do a multiple sequence alignment on OCR results.

            Handwritten pinned labels do not always OCR well. This program will combine
            an OCRed file from multiple OCR runs, typically with different models, into
            a single Multiple Sequence Alignment (MSA). I then take the consensus
            sequence of the MSA. The hope is that the consensus sequence is better than
            the best OCR result.

            For example:

            That is if I am given a set of strings like:
                MOJAVE DESERT, PROVIDENCE MTS.: canyon above
                E. MOJAVE DESERT , PROVIDENCE MTS . : canyon above
                E MOJAVE DESERT PROVTDENCE MTS. # canyon above
                Be ‘MOJAVE DESERT, PROVIDENCE canyon “above

            I should get back something similar to the following. The exact return value
            will depend on the substitution matrix, gap, and skew penalties passed to
            the function.

                ⋄⋄⋄⋄MOJAVE DESERT, PROVIDENCE MTS.: canyon ⋄above
                E.⋄ MOJAVE DESERT, PROVIDENCE MTS.: canyon ⋄above
                E⋄⋄ MOJAVE DESERT⋄ PROVTDENCE MTS.# canyon ⋄above
                Be ‘MOJAVE DESERT, PROVIDENCE ⋄⋄⋄⋄⋄⋄canyon “above

            Where "⋄" characters are used to represent gaps in the alignments. Gaps do
            not appear in the consensus sequence.

            The consensus sequence is (depending on alignment & consensus parameters):

                E MOJAVE DESERT, PROVIDENCE MTS.: canyon above

            Note that alignments are based on a rough estimate of character similarity.
            For example, "o" and "c" are considered closer together than "z" and "W".
            """,
        ),
    )
    arg_parser.add_argument(
        "--ocr-file",
        type=Path,
        required=True,
        metavar="path",
        help="""These CSV files contain results from OCR runs. You may use globs.""",
    )
    arg_parser.add_argument(
        "--consensus-file",
        type=Path,
        required=True,
        metavar="path",
        help="""Write the multiple sequence consensuses to this CSV file.""",
    )
    arg_parser.add_argument(
        "--log-file",
        type=Path,
        metavar="path",
        help="""Append logging notices to this file. It also logs the script arguments
            so you may use this to keep track of what you did.""",
    )
    arg_parser.add_argument(
        "--notes",
        metavar="string",
        help="""Notes for logging. They only appear in the log file.""",
    )
    ns = arg_parser.parse_args(args)
    return ns


if __name__ == "__main__":
    ARGS = parse_args()
    msa_ocr_results(ARGS)
