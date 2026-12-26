# Intel instruction references

The unmodified offline Intel Intrinsics Guide archive is
`intel-intrinsics-guide.zip`. Open
`Intel Intrinsics Guide/index.html` to browse the extracted guide offline.
The extracted `files/data.js` contains the machine-readable intrinsic data.

- [Intel download page](https://www.intel.com/content/www/us/en/content-details/764289/intel-intrinsics-guide-download.html)
- [Archive](https://cdrdv2.intel.com/v1/dl/getContent/764289)
- Archive version 3.6.4, dated 12/14/2022
- SHA-256 `0f750ad76bcc5b6a7e7484213c65f05c5685fb5e8d250dba6644316741bd8a42`

The guide describes compiler intrinsics. Many scalar, system and x87
instructions have no corresponding intrinsic. Consult the
[Intel SDM](https://www.intel.com/content/www/us/en/developer/articles/technical/intel-sdm.html)
for instruction encodings, flags, exceptions and privilege rules.
`../intel-sdm-vol2-2024.pdf` is the combined instruction reference.

- [SDM PDF source](https://cdrdv2-public.intel.com/843829/325383-sdm-vol-2abcd-dec-24.pdf)
- SHA-256 `55b64951731ef661f8a7922b665e649715e3b3a7db06e4ff15158b875ccd1dce`

The CSV files are generated name indexes. A name match does not establish
semantic equivalence or test coverage. The ISA index uses the first
underscore-delimited token in each test filename as its mnemonic. The
decoder index lists output names and candidate test filenames. Generic
families and aliases can require manual matching.

```sh
python3 scripts/audit_isa_reference.py > references/intrinsics/rtl-sse-index.csv
python3 scripts/audit_isa_reference.py --kind tests > references/intrinsics/isa-test-index.csv
python3 scripts/audit_isa_reference.py --kind decode > references/intrinsics/decoder-form-index.csv
```

Intel's notices remain in the extracted guide. See
`Intel Intrinsics Guide/files/notices-and-disclaimers.html`.
