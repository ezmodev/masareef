# مصاريف

تطبيق ويب عربي لمتابعة مصاريف الشهر، بيتثبت على الموبايل وبيشتغل من غير نت.

- الدخل والمصاريف، والبنود اللي بتتكرر كل شهر
- ميزانية لكل بند
- الأقساط، والسلف فلوس أو دهب
- الادخار فلوس أو دهب
- تنبيهات بالمواعيد القريبة والبنود اللي عدّت الميزانية

البيانات محفوظة على جهاز المستخدم بس، ومفيش سيرفر. من الإعدادات تقدر تاخد نسخة احتياطية وترجّعها.

## Development

```
npm install
npm run dev            # local server
npm test               # calculations
npm run build          # the app, in dist/
npm run build:preview  # one HTML file with sample data, in dist-preview/
```

- `src/domain.ts`: data model and every calculation, tested in `src/domain.test.ts`
- `src/store.ts`: saving on the device, undo, damaged-data handling
- `src/screens.tsx`, `src/Entry.tsx`, `src/forms.tsx`, `src/Panels.tsx`: the interface
- `src/art.tsx`: bead strings, collar, scale and gold drawings
- `.github/workflows/deploy.yml`: tests every pull request and publishes `main` to GitHub Pages
