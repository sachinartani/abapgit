# abapGit Clean Core pre-pull prototype

This is a trial standalone abapGit report based on the source supplied in chat. It adds a pre-pull scan to the Pull confirmation flow and changes the report name to `ZABAPGIT_STANDALONE_CC`.

## Install

1. In `SE38`, create report `ZABAPGIT_STANDALONE_CC`.
2. Upload [zabapgit_standalone_cc.abap](zabapgit_standalone_cc.abap) as its source and activate it.
3. Run this report, connect it to an online GitHub repository, and select Pull.
4. When asked, save the HTML report. If the save is cancelled or fails, the pull is cancelled too.
5. If the selected incoming objects contain Level C or D dependencies, review the report and choose **Pull anyway** or **Cancel pull** in the confirmation popup.

The SAP application server needs outbound HTTPS access to `raw.githubusercontent.com` with SSL configured. The HTML report is saved through the SAP GUI frontend file dialog.

## Data sources and level rules

The first pull in an SAP GUI session reads two SAP Cloudification Repository files. The release file is currently set to SAP Cloud ERP Private latest; change `c_release_url` in the local class if you want to assess against a different target release. The other file contains SAP's classic API and no API classifications.

This prototype derives a per-imported-object level from its lowest detected dependency:

- **A:** release state `released`.
- **B:** classification `classicAPI`.
- **C:** `notToBeReleased`, deprecated with a successor, or an internal SAP object found in local TADIR but absent from the Cloudification files.
- **D:** classification `noAPI`, deprecated without a successor, or a detected direct write to an SAP table.
- **U:** a state value the prototype does not recognize.

If the files disagree, this prototype gives `released` priority, then `noAPI`, then `classicAPI`. It prints both state values in the report when both are present. Level C and D findings trigger the popup; A and B findings do not.

SAP describes A as released APIs, B as classic APIs, C as internal objects, and D as explicitly not recommended objects or techniques. ATC remains the authoritative code-level check. [SAP's Clean Core level overview](https://news.sap.com/2025/08/extend-sap-s4hana-cloud-right-way-clean-clear/)

## What the scan reports

The HTML contains an overall lowest detected level for each selected incoming object, plus each catalogued reference, its SAP state, successor object(s), source file, and line number. For example, the SAP release data lists `MARA` as `notToBeReleased` with multiple successors; `I_PRODUCT` is among them. This is a recommendation to review, not a one-to-one code migration.

The scanner reads `.abap`, `.asddls`, `.asbdef`, and `.asdcls` source files from the fetched Git tree, filtered to objects selected for import. It uses identifier matching and a small set of source-context checks to look up uncatalogued objects in TADIR. It does not fully parse ABAP syntax. Dynamic SQL, macro expansion, multiline write statements, references assembled at runtime, enhancement techniques, and names in literals or inline comments can be missed or misreported. The result is a preflight aid, not a substitute for ATC or developer review.

The default D check catches common same-line `UPDATE`, `INSERT`, `MODIFY`, and `DELETE` writes to SAP tables. It does not rewrite incoming code.

## ABAP activation note

The `classify` method's `RETURNING` parameter and the other one-character level fields use the named type `ty_level` (defined as `TYPE c`, which defaults to length 1). No class-method parameter in the added class declares `TYPE c LENGTH 1`. The scanner keeps its parsed token as `string` for string-based method parameters and uses a separate `TADIR-OBJ_NAME` value for DDIC table keys and lookups. The HTML report uses a hyphen before its generated timestamp so the label cannot be read as an ABAP string-template delimiter. The source has been statically reviewed, but activation still needs to be confirmed in your SAP release and system.

## Trial target

The test repository must use abapGit's serialized object layout. A raw file named `zmat_cc_simple.abap` is not a serialized ABAP report. Upload the two files in `outputs/src` into a `src` folder at the GitHub repository root:

- `src/zmat_cc_simple.prog.abap`
- `src/zmat_cc_simple.prog.xml`

Remove the old root-level `zmat_cc_simple.abap` from GitHub. The standalone abapGit defaults to `/src/`; the `PROG` filename and XML metadata identify the report object. You do not need to add a package metadata file for this test; the report will be assigned to the target package chosen in SAP.

This prototype cancels a pull when no incoming objects are selected and the repository's root package is marked for deletion. Before confirming any pull, verify the preview shows `PROG ZMAT_CC_SIMPLE` as an incoming object and does not mark the target package for deletion. Once the files are in the correct layout, pull them using this standalone fork. The HTML report should show `MARA`, its Cloudification state, listed successors, the imported object and source line, and an overall Level C result. A direct same-line write to an SAP table should be assessed as D and trigger the confirmation popup.

The standalone source is a fork-sized artifact. When updating abapGit from upstream, reapply the local class and its call in `zcl_abapgit_gui_page_pull=>pull`.
