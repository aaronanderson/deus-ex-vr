#include <cstddef>
#include <cstdio>
#include <stdexcept>
#include "texture_pixels.h"
struct PaletteColor {unsigned char R,G,B,A;};
static void require(bool value,const char* message){if(!value)throw std::runtime_error(message);}
int main(){
    PaletteColor palette[256]{};palette[0]={210,140,90,0};
    palette[1]={255,0,0,0};palette[2]={0,255,0,0};palette[3]={0,0,255,0};
    palette[4]={210,140,90,0};
    const unsigned char indices[]={1,2,3,4,0};unsigned char pixels[20]{};
    paletteToRgba(palette,indices,pixels,5,false);
    require(pixels[0]==255&&pixels[1]==0&&pixels[2]==0,"Red palette entry became another color");
    require(pixels[4]==0&&pixels[5]==255&&pixels[6]==0,"Green palette entry changed");
    require(pixels[8]==0&&pixels[9]==0&&pixels[10]==255,"Blue palette entry became another color");
    require(pixels[12]==210&&pixels[13]==140&&pixels[14]==90,"Warm skin-like palette color changed channel order");
    for(int i=0;i<5;++i)require(pixels[i*4+3]==255,"Nonmasked palette pixels must be opaque despite palette alpha metadata");
    paletteToRgba(palette,indices,pixels,5,true);
    require(pixels[19]==0&&pixels[15]==255,"Masked transparency must apply only to index zero");
    printf("Passed: red/green/blue palette channels, warm skin color, opaque palette alpha and masked index zero.\n");
}
