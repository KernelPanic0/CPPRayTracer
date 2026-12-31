#pragma once
#include "MaterialType.hpp"
#include "HitRecord.hip"
#include "Ray.hip"

#ifndef __HIPCC__
#define __host__
#define __device__
#endif

struct Diffuse {
  Triplet albedo;
  float roughness;
  float subsurfaceAmount;

  __host__ __device__ static Diffuse Make(Triplet albedo) {
    Diffuse m;
    m.albedo = albedo;
    m.roughness = 0.1;
    m.subsurfaceAmount = 0.1;

    return m;
  }

  __device__ inline float FresnelTerm(Vector3 w, Vector3 n, float grazingFresnel) const {
    float cosTheta = fabsf(Vector3::Dot(n, w));
    float m = 1.0f - cosTheta;

    float diffuseWeight = (m * m) * (m * m) * m;
    float schlickFresnel = 1.0f + (grazingFresnel - 1.0f) * diffuseWeight;

    return schlickFresnel;
  }

  __device__ bool Scatter(const Ray &rayIn, const HitRecord &hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
    Vector3 wi = -Vector3::UnitVector(rayIn.direction);
    Vector3 wo = Vector3::UnitVector(hitRecord.normal + Vector3::RandomUnitVector(dCurandState));

    if (wo.NearZero())
      wo = hitRecord.normal;

    Vector3 h = Vector3::UnitVector(wi + wo);
    float nwo = fabsf(Vector3::Dot(hitRecord.normal, wo));
    float nwi = fabsf(Vector3::Dot(hitRecord.normal, wi));
    float hwo = fabsf(Vector3::Dot(h, wo));

    float grazingFresnel = 0.5f + 2.0f * roughness * powf(hwo, 2.0f);
    float fdin = FresnelTerm(wi, hitRecord.normal, grazingFresnel);
    float fdout = FresnelTerm(wo, hitRecord.normal, grazingFresnel);

    Triplet baseDiffuse = albedo / M_PI * (fdin * fdout) * nwo;
    float ssGrazingFresnel = roughness * powf(hwo, 2.0f);
    float ssfdin = FresnelTerm(wi, hitRecord.normal, ssGrazingFresnel);
    float ssfdout = FresnelTerm(wo, hitRecord.normal, ssGrazingFresnel);

    Triplet subsurface = 1.25 * albedo / M_PI * (ssfdin * ssfdout * (1.0f / (nwi + nwo) - 0.5) + 0.5) * nwo;
    Triplet diffuse = (1.0f - subsurfaceAmount) * baseDiffuse + subsurfaceAmount * subsurface;
    
    scattered = Ray(hitRecord.point + hitRecord.normal * 0.0001f, wo);
    attenuation = diffuse * (M_PI / nwo);
    return true;
  }

  __device__ Triplet Emitted() const { return Triplet(0, 0, 0); }
};

struct Clearcoat {
  Triplet albedo;
  float geometricRoughness;

  __host__ __device__ static Clearcoat Make(Triplet albedo = Triplet(1, 1, 1), float clearcoatGloss = 0.9f) {
    Clearcoat m;
    m.albedo = albedo;
    m.geometricRoughness = (1 - clearcoatGloss) * 0.1 + clearcoatGloss * 0.001;

    return m;
  }

  __device__ inline float Lambda(Vector3 dir) const {
    float numerator = powf(dir.x * 0.25f, 2) + powf(dir.y * 0.25f, 2);
    float denominator = powf(dir.z, 2);
    float lambda = (sqrtf(1.0f + numerator / denominator) - 1.0f) / 2.0f;

    return lambda;
  }

  __device__ bool Scatter(const Ray &rayIn, const HitRecord &hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
    Frame frame(hitRecord.normal);

    float x = hiprand_uniform(dCurandState);
    float y = hiprand_uniform(dCurandState);

    float roughnessSquared = geometricRoughness * geometricRoughness;
    float cosElevation = sqrtf((1 - powf(roughnessSquared, 1 - x)) / (1 - roughnessSquared));
    float sinElevation = sqrtf(fmaxf(0.f, 1 - cosElevation * cosElevation));
    float hAzimuth = 2 * M_PI * y;

    Vector3 h = frame.ToWorld(Vector3::UnitVector(Vector3(
        sinElevation * cosf(hAzimuth),
        sinElevation * sinf(hAzimuth),
        cosElevation
    )));
    Vector3 wi = -Vector3::UnitVector(rayIn.direction);
    Vector3 wo = 2 * Vector3::Dot(wi, h) * h - wi;

    if (Vector3::Dot(hitRecord.normal, wo) <= 0.0f)
        return false;

    // Fresnel term
    float r0 = 0.04f;
    float cosThetaD = fabsf(Vector3::Dot(h, wo));
    float m = 1.0f - cosThetaD;

    float clearcoatWeight = (m * m) * (m * m) * m;
    float schlickFresnel = r0 + (1 - r0) * clearcoatWeight;

    // Distribution term
    float distribution = (roughnessSquared - 1) / (M_PI * logf(roughnessSquared) * (1 + (roughnessSquared - 1) * powf(frame.ToLocal(h).z, 2)));
    
    // Masking term
    float masking = 1 / (1 + Lambda(frame.ToLocal(wi))) * 1 / (1 + Lambda(frame.ToLocal(wo)));

    float clearcoat = schlickFresnel * distribution * masking / (4 * fabsf(Vector3::Dot(hitRecord.normal, wi)));
    float weight = schlickFresnel * masking * Vector3::Dot(hitRecord.normal, wo) * fabsf(Vector3::Dot(h, wo)) / fabsf((Vector3::Dot(hitRecord.normal, wi) * cosElevation));

    scattered = Ray(hitRecord.point + hitRecord.normal * 0.0001f, wo);
    attenuation = Triplet(weight, weight, weight);

    return true;
  }

  __device__ Triplet Emitted() const { return Triplet(0, 0, 0); }
};

struct Sheen {
  Triplet sheen; // precomputed tint; the albedo itself is no longer needed

  static constexpr float kTintAmount = 0.5f;

  __host__ __device__ static Sheen Make(Triplet albedo) {
    // Rec. 709 luma coefficients https://en.wikipedia.org/wiki/Rec._709
    float luminance = Vector3::Dot(Triplet(0.2126, 0.7152, 0.0722), albedo);
    Triplet realTint = luminance > 0.0 ? albedo * (1.0 / luminance) : Triplet(1, 1, 1);

    Sheen m;
    m.sheen = Triplet(1.0f - kTintAmount) + Triplet(kTintAmount) * realTint;
    return m;
  }

  __device__ bool Scatter(const Ray &rayIn, const HitRecord &hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
    Vector3 scatterDirection = Vector3::UnitVector(hitRecord.normal + Vector3::RandomUnitVector(dCurandState));
    if (scatterDirection.NearZero())
      scatterDirection = hitRecord.normal;

    Vector3 halfVector = Vector3::UnitVector(scatterDirection - rayIn.direction);

    float cosThetaD = fabsf(Vector3::Dot(halfVector, scatterDirection));
    float m = 1.0f - cosThetaD;
    float sheenWeight = (m * m) * (m * m) * m;

    attenuation = static_cast<float>(M_PI) * sheen * sheenWeight;
    scattered = Ray(hitRecord.point + hitRecord.normal * 0.0001f, scatterDirection);
    return true;
  }

  __device__ Triplet Emitted() const { return Triplet(0, 0, 0); }
};

struct Glass {
  float indexOfRefraction;

  __host__ __device__ static Glass Make(float indexOfRefraction = 2.417f) {
    Glass m;
    m.indexOfRefraction = indexOfRefraction;
    return m;
  }

  __device__ static float Reflectance(float cosine, float refractionIndex) {
    // Schlick approximation
    float r0 = (1.0f - refractionIndex) / (1.0f + refractionIndex);
    r0 = r0 * r0;

    float m = 1.0f - cosine;
    return r0 + (1.0f - r0) * (m * m) * (m * m) * m;
  }

  __device__ bool Scatter(const Ray &rayIn, const HitRecord &hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
    attenuation = Triplet(1, 1, 1);
    float refractionIndex = hitRecord.frontFace ? (1.0f / indexOfRefraction) : indexOfRefraction;
    float cosTheta = fminf(Vector3::Dot(-rayIn.direction, hitRecord.normal), 1.0f);
    float sinTheta = sqrtf(1.0f - cosTheta * cosTheta);

    Vector3 out;
    bool canRefract = refractionIndex * sinTheta < 1.0f;

    if (!canRefract || Reflectance(cosTheta, refractionIndex) > hiprand_uniform(dCurandState)) {
      out = Vector3::Reflect(Vector3::UnitVector(rayIn.direction), hitRecord.normal);
    } else {
      out = Vector3::Refract(Vector3::UnitVector(rayIn.direction), hitRecord.normal, refractionIndex);
    }

    scattered = Ray(hitRecord.point + (Vector3::Dot(out, hitRecord.normal) > 0.0f ? hitRecord.normal : -hitRecord.normal) * 0.0001f, out);
    return true;
  }

  __device__ Triplet Emitted() const { return Triplet(0, 0, 0); }
};

struct Metal {
  Triplet albedo;
  float fuzz;

  __host__ __device__ static Metal Make(Triplet albedo, float fuzz = 0.0f) {
    Metal m;
    m.albedo = albedo;
    m.fuzz = fuzz;
    return m;
  }

  __device__ bool Scatter(const Ray &rayIn, const HitRecord &hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
    Vector3 reflected = Vector3::Reflect(Vector3::UnitVector(rayIn.direction), hitRecord.normal);
    scattered = Ray(hitRecord.point + hitRecord.normal * 0.0001f, reflected + fuzz * Vector3::RandomUnitVector(dCurandState));
    attenuation = albedo;
    return Vector3::Dot(scattered.direction, hitRecord.normal) > 0;
  }

  __device__ Triplet Emitted() const { return Triplet(0, 0, 0); }
};

struct DiffuseLight {
  Triplet emit;
  float intensity;

  __host__ __device__ static DiffuseLight Make(Triplet emit, float intensity) {
    DiffuseLight m;
    m.emit = emit;
    m.intensity = intensity;
    return m;
  }

  __device__ bool Scatter(const Ray &, const HitRecord &, Triplet &, Ray &, hiprandState *) const {
    return false;
  }

  __device__ Triplet Emitted() const { return emit * intensity; }
};

struct Material {
    MaterialType type;
    union {
        Diffuse diffuse;
        Metal metal;
        Clearcoat clearcoat;
        Glass glass;
        Sheen sheen;
        DiffuseLight diffuseLight;
    };

    __device__ bool Scatter(Ray rayIn, HitRecord hitRecord, Triplet &attenuation, Ray &scattered, hiprandState *dCurandState) const {
        switch (type) {
            case MaterialType::DiffuseLight: return false;
            case MaterialType::Diffuse: return diffuse.Scatter(rayIn, hitRecord, attenuation, scattered, dCurandState);
            case MaterialType::Metal: return metal.Scatter(rayIn, hitRecord, attenuation, scattered, dCurandState);
            case MaterialType::Clearcoat: return clearcoat.Scatter(rayIn, hitRecord, attenuation, scattered, dCurandState);
            case MaterialType::Glass: return glass.Scatter(rayIn, hitRecord, attenuation, scattered, dCurandState);
            case MaterialType::Sheen: return sheen.Scatter(rayIn, hitRecord, attenuation, scattered, dCurandState);
        }
    }

    __host__ __device__ Material(MaterialType type, Triplet albedo, float fuzz, float intensity) : type(type) {
        switch (type) {
        case MaterialType::Diffuse:
            diffuse = Diffuse::Make(albedo);
            break;

        case MaterialType::Metal:
            metal = Metal::Make(albedo, fuzz);
            break;

        case MaterialType::Clearcoat:
            clearcoat = Clearcoat::Make(albedo, 0.7);
            break;

        case MaterialType::Glass:
            glass = Glass::Make();
            break;

        case MaterialType::Sheen:
            sheen = Sheen::Make(albedo);
            break;

        case MaterialType::DiffuseLight:
            diffuseLight = DiffuseLight::Make(albedo, intensity);
            break;
        }
    }

    __device__ Triplet Emitted() const {
        switch (type) {
            case MaterialType::DiffuseLight: return diffuseLight.Emitted();
        }
        return Triplet(0, 0, 0);
    }
};