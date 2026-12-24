# Design decisions

White surfaces, DM Sans with Lithuanian characters, a four-pixel spacing scale, 44 px controls, violet focus outlines and a green navigation accent. [Green labels can bias perceived healthfulness](https://pubmed.ncbi.nlm.nih.gov/23444895/), so green identifies actions and selected navigation, never a food rating. [Research on color associations](https://pubmed.ncbi.nlm.nih.gov/39806242/) links white, green and blue to calmer feelings and yellow and orange to energetic ones. Use citrus, blue and berry accents sparingly. Nutrient colors are design choices. Always pair them with text and units. Red indicates destructive actions and errors. Test to [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/).

| Screen      | Phone                                                      | Desktop                                         |
| ----------- | ---------------------------------------------------------- | ----------------------------------------------- |
| Diary       | Date, daily summary then meal rows above bottom navigation | Daily summary beside meal groups                |
| Food picker | Search, touch rows, separate detail view                   | Constrained search column with a clear way back |
| Portion     | Stacked fields, preview, save in document flow             | Centered editor, related inputs side by side    |

Only expose sections as their routes become functional. Keep sensitive form data out of browser storage.

[Vilnius University research](https://journals.vu.lt/psichologija/en/article/download/34682/33640) also found frequent associations between yellow and joy among Lithuanian respondents. The interface uses warm yellow for the breakfast and energy illustrations. Color association research does not establish a universal palette for specific macronutrients.
