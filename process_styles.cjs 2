const fs = require('fs');
const path = require('path');

function processDir(dir) {
  const items = fs.readdirSync(dir);
  for (const item of items) {
    const fullPath = path.join(dir, item);
    if (fs.statSync(fullPath).isDirectory()) {
      processDir(fullPath);
    } else if (fullPath.endsWith('.tsx') || fullPath.endsWith('.ts')) {
      let content = fs.readFileSync(fullPath, 'utf8');
      const originalContent = content;

      // Safe Area - skip for now as not all classes might be directly replaceable this way

      // Font System
      // Page Title
      content = content.replace(/text-2xl font-extrabold/g, 'text-[28px] leading-[34px] font-bold');
      content = content.replace(/text-3xl font-extrabold/g, 'text-[28px] leading-[34px] font-bold');
      content = content.replace(/text-2xl font-bold/g, 'text-[28px] leading-[34px] font-bold');
      content = content.replace(/text-3xl font-bold/g, 'text-[28px] leading-[34px] font-bold');

      // Section Title
      content = content.replace(/text-xl font-bold/g, 'text-[18px] font-semibold');
      content = content.replace(/text-lg font-bold/g, 'text-[18px] font-semibold');
      content = content.replace(/text-xl font-semibold/g, 'text-[18px] font-semibold');
      
      // Card Title
      content = content.replace(/text-base font-bold/g, 'text-[15px] font-semibold');
      content = content.replace(/text-base font-semibold/g, 'text-[15px] font-semibold');

      // Button System
      // Primary / Secondary 
      content = content.replace(/h-12 w-full/g, 'h-11 w-full');
      content = content.replace(/h-12 /g, 'h-11 ');
      // Card system
      content = content.replace(/rounded-3xl/g, 'rounded-2xl');
      content = content.replace(/rounded-2xl p-4/g, 'rounded-2xl p-3');
      content = content.replace(/rounded-2xl p-5/g, 'rounded-2xl p-3');
      content = content.replace(/rounded-2xl p-6/g, 'rounded-2xl p-3');

      // Feed Tabs
      content = content.replace(/h-12/g, 'h-11'); // general
      
      // Never use max-widths > 430px for mobile 
      content = content.replace(/max-w-2xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-md/g, 'max-w-[430px]');
      content = content.replace(/max-w-lg/g, 'max-w-[430px]');
      content = content.replace(/max-w-xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-3xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-4xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-5xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-6xl/g, 'max-w-[430px]');
      content = content.replace(/max-w-7xl/g, 'max-w-[430px]');

      // Never use container padding > px-4
      content = content.replace(/px-6/g, 'px-4');
      content = content.replace(/px-8/g, 'px-4');
      content = content.replace(/p-6/g, 'p-4');
      content = content.replace(/p-8/g, 'p-4');

      // Header is 56px = h-14
      // We replaced h-16 in TopNav manually, but let's check general
      if (originalContent !== content) {
        fs.writeFileSync(fullPath, content, 'utf8');
      }
    }
  }
}

try {
  processDir(path.join(process.cwd(), 'src/components'));
  processDir(path.join(process.cwd(), 'src/hooks'));
  console.log('done modifying general styles');
} catch(e) {
  console.log(e);
}
