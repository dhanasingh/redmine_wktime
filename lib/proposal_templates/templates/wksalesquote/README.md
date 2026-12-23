# Sales Quote DOCX templates

Put your company's Word templates (`.docx`) in this folder. Each template appears in the **DOCX** menu of a saved sales quote, next to "Also available in: PDF | CSV". If the folder has no `.docx` file, the menu is hidden.

The plugin ships one plain template, `Standard.docx`, with the quote number, date, addresses, items, taxes and total. **Do not edit it directly**, because a plugin upgrade replaces it. Copy it under a new name and edit the copy. Keep a copy of your templates outside the plugin as well.

## Adding a template

1. Copy `Standard.docx` under a new name, or start a new Word document.
2. Add your logo and text. Wherever a quote value should go, type a `[[Marker]]` from the list below.
3. Save it as `.docx` in this folder. The server does not need a restart.

`Standard.docx` leaves out `[[Description]]` and the `Terms` list, because their markers stay in the document when they are blank. Add them to your copy if you use them.

The file name becomes the menu name:
- `_` and `-` turn into spaces.
- Each word is capitalized, except words already in capitals.
- For example, `Our_proposal.docx` shows as "Our Proposal", and `AMC_support.docx` shows as "AMC Support".
- Word's temporary `~$...` files are skipped.

The downloaded file is named `<quote number>-<file name>.docx`. The file name part is lower case, with `_` in place of spaces and dashes.

## Markers

Markers are case-sensitive: write `[[CustomerName]]`, not `[[customername]]`. They work in the body, the headers and the footers.

### Single values

| Marker | Value |
|---|---|
| `[[ProposalTitle]]` | Customer name (account or contact) |
| `[[CustomerName]]` | Customer name |
| `[[ProposalDate]]` | Quote date |
| `[[QuoteNumber]]` | Quote number |
| `[[CompanyName]]` | Redmine application title (Administration → Settings) |
| `[[SupplierAddress]]` | Name and address of your main location |
| `[[CustomerAddress]]` | Customer name and address; for an account, also its GST number |
| `[[Description]]` | Quote description |
| `[[CustomerRequirement]]` | Quote description (the same value as `[[Description]]`) |
| `[[Currency]]` | Currency of the first quote row |
| `[[GrandTotal]]` | Total of all rows, including taxes and round-off |
| `[[AmountInWords]]` | Grand total in words, followed by "Only" |

Addresses keep their line breaks. Dates use Redmine's date format.

### Repeating rows

A table row that contains a list marker is repeated once for each record. A paragraph outside a table repeats the same way, for example a bullet point. Use markers from only one list in each row.

| List | Records |
|---|---|
| `Items` | Quote items (tax and round-off rows are not included) |
| `Taxes` | Tax rows, followed by the round-off row |
| `Terms` | Sales Quote Components (ERPmine settings, CRM tab) |

`Items` and `Taxes` markers:
- `Index`, `Name`, `BillingType`, `Rate`, `Quantity`, `Currency`, `Amount`, `StartDate`, `EndDate`.
- Examples: `[[Items.Name]]`, `[[Taxes.Rate]]`.
- `Index` counts 1, 2, 3...
- A tax rate ends with `%` and has no currency.
- `StartDate` and `EndDate` are the quote's start and end dates, the same on every row.

`Terms` markers:
- `Index`, `Name`, `Value`.
- Example: `[[Terms.Name]]`.

## Good to know

- **Blank single value:** the marker stays in the document. For example, `[[Description]]` stays when the quote has no description, so you can find it and fill it in Word. A blank value in a repeated row is simply left empty.
- **Unknown marker:** a marker that is not in the lists above stays as typed. Use this for text you fill in by hand, such as `[[SupportHours]]`.
- **Empty lists:** a quote with no items or no taxes loses that row. A `Terms` row stays as typed when there are no components.
- **Fields:** Word does not update fields, such as a table of contents, when it opens the file. To refresh one, right-click it and choose Update Field.
- **Formatting:** type each marker in one go. If parts of a marker have different formatting, the value takes the formatting of the marker's first character.
