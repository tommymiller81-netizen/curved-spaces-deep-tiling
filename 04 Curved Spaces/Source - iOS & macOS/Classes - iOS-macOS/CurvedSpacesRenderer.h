//	CurvedSpacesRenderer.h
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt


#import "GeometryGamesRenderer.h"

//	Added November 2026 (version 6.0.1):  the legend's image (see -encodeLegendWithEncoder:…),
//	premultiplied RGBA in sRGB;  the caller releases it.
CGImageRef	CreateLegendImage(NSString *aText, double aFontSizePx, bool aLightBackgroundFlag, double aMaxWidthPx);

@interface CurvedSpacesRenderer : GeometryGamesRenderer

- (id)initWithLayer:(CAMetalLayer *)aLayer device:(id<MTLDevice>)aDevice
	multisampling:(bool)aMultisamplingFlag depthBuffer:(bool)aDepthBufferFlag stencilBuffer:(bool)aStencilBufferFlag;

- (void)setUpGraphicsWithModelData:(ModelData *)md;
- (void)shutDownGraphicsWithModelData:(ModelData *)md;

- (NSDictionary<NSString *, id> *)prepareInflightDataBuffersAtIndex:(unsigned int)anInflightBufferIndex modelData:(ModelData *)md;
- (NSDictionary<NSString *, id> *)prepareInflightDataBuffersForOffscreenRenderingAtSize:(CGSize)anImageSize modelData:(ModelData *)md;
- (bool)wantsClearWithModelData:(ModelData *)md;
- (ColorP3Linear)clearColorWithModelData:(ModelData *)md;
- (void)encodeCommandsToCommandBuffer:(id<MTLCommandBuffer>)aCommandBuffer
		withRenderPassDescriptor:(MTLRenderPassDescriptor *)aRenderPassDescriptor
		inflightDataBuffers:(NSDictionary<NSString *, id> *)someInflightDataBuffers
		modelData:(ModelData *)md;

@end
