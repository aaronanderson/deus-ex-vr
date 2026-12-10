#pragma once
// UE1's P8 palette uses FColor's R,G,B,A fields. D3D11's R8G8B8A8
// upload needs that same channel order; it is not a D3D9 BGRA surface.
template<class PaletteColor>
inline void paletteToRgba(const PaletteColor* palette,const unsigned char* indices,
                          unsigned char* rgba,size_t count,bool masked){
    for(size_t i=0;i<count;++i){
        const auto& color=palette[indices[i]];
        rgba[i*4]=color.R;rgba[i*4+1]=color.G;rgba[i*4+2]=color.B;
        rgba[i*4+3]=masked&&indices[i]==0?0:255;
    }
}
