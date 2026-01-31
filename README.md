Script is provided without warranty or support. Use at your own risk.
Script was created utilizing Generative AI tools to help debug code and priortize efficiency. ChatGPT was the tool utilized. If you have moral issues with anything that was created using AI, I would recommend using a different upscaling script/tool. Rimsort is linux capable and includes TODDS compression which I do not believe utilized Generative AI.
This script was created by a new linux user, utilizing Generative AI to learn Bash. While debugging was primarily done using AI, I am going through this process to teach myself bash and required me to ask many questions through ChatGPT to get a better understanding on what I'm doing. 

I have no plans to copyright or protect the code and it should be considered open-source. This is primarily done because I'm flakey, and will likely abandon support if I grow tired of Rimworld and move onto other projects and games. Secondarily, I do not feel I have an intellectual claim to code that was partially written utilizing Generative AI.

Script should be considered Early Alpha and not ready for mainstream use.

Requires AMD Compressonator: https://gpuopen.com/compressonator/
Requires ImageMagick: https://imagemagick.org/#gsc.tab=0

- Alpha Version 0.1
  + Features:
    - Auto-detects Linux installation for Steam and Workshop files
    - Collector that analyzes PNG files in the game folder, local mods folder, and workshop fodler
      + Splits image files based on size between the graphics card and processor for best possible upscaling and conversion to DDS. Requires an 8GB VRAM graphics card.
        - Files over 512KB will be processed by the graphics card
        - Files under 512KB will be processed by the processor
      + Processor will process files in parallel utilizing all cores
      + Incompatiable graphics card will automatically fallback to using the processor
      + ImageMagick is used to create a temporary copy of files being processed, flip them to be the correct format, then Compressonator will upscale and convert them to DDS

- Bugs/Areas of Improvement:
  + Collector needs a progress bar implemented. Takes ~30 mintues to scan images based on modlist size, but doesn't show any progress
  + Compressonator is not very performant. While providing excellent graphic fidelity for Linux users, the trade-off is long conversion times. 73K Files takes +3 hours to convert while similar windows products can produce similar graphic fidelity in 90% less of the time.
  + Script needs a user-friendly gui, will be implemented once other bugs are removed
